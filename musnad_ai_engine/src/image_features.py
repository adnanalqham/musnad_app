"""Visual Feature Extraction modules for MUSNAD AI Phase 3.

Provides two complementary, free, local CPU extractors:
1. ClassicalImageDescriptor (384-D): HSV color histogram (256-D) +
   spatial Sobel gradient orientation/magnitude grid (128-D). Used as a
   transparent classical Computer Vision baseline.
2. OnnxMobileNetV2Embedder (1280-D): Pretrained MobileNetV2-12 (ImageNet-1K)
   penultimate global-average-pooled embedding run via ONNX Runtime CPU.
   Supports both standard ImageNet center-crop and non-cropping aspect-pad
   preprocessing (crucial for tall museum plaques & wide sculptural friezes).
"""

from __future__ import annotations

from io import BytesIO
from pathlib import Path

import numpy as np
import onnx
import onnxruntime as ort
from PIL import Image, ImageOps

IMAGENET_MEAN = np.array([0.485, 0.456, 0.406], dtype=np.float32)
IMAGENET_STD = np.array([0.229, 0.224, 0.225], dtype=np.float32)
ALLOWED_IMAGE_FORMATS = {"JPEG", "PNG", "WEBP"}
MAX_IMAGE_BYTES = 10 * 1024 * 1024  # 10 MB

# Neutral museum plinth RGB used when aspect-padding without cropping
MUSEUM_PAD_RGB = (233, 226, 212)


def l2_normalize(vec: np.ndarray) -> np.ndarray:
    norm = float(np.linalg.norm(vec))
    if norm <= 1e-12:
        return np.zeros_like(vec, dtype=np.float32)
    return (vec / norm).astype(np.float32)


def open_validated_image(source: Path | bytes | BytesIO) -> Image.Image:
    """Open, validate raster format/size, apply EXIF orientation, and convert to RGB."""
    if isinstance(source, (bytes, bytearray)):
        if len(source) == 0:
            raise ValueError("Uploaded image file is empty.")
        if len(source) > MAX_IMAGE_BYTES:
            raise ValueError("Image exceeds maximum allowed size of 10 MB.")
        bio = BytesIO(source)
        img = Image.open(bio)
    elif isinstance(source, BytesIO):
        img = Image.open(source)
    else:
        p = Path(source)
        if not p.exists():
            raise FileNotFoundError(f"Image not found: {p}")
        if p.stat().st_size > MAX_IMAGE_BYTES:
            raise ValueError("Image exceeds maximum allowed size of 10 MB.")
        img = Image.open(p)

    fmt = (img.format or "").upper()
    if fmt and fmt not in ALLOWED_IMAGE_FORMATS:
        raise ValueError(
            f"Unsupported image format '{fmt}'. Only JPEG, PNG, and WebP are permitted."
        )
    img.load()
    img = ImageOps.exif_transpose(img)
    return img.convert("RGB")


def ensure_embedding_onnx(full_model_path: Path, embed_model_path: Path) -> Path:
    """Expose penultimate tensor '472' (1280-D pooled feature) from MobileNetV2-12 ONNX."""
    if embed_model_path.exists():
        return embed_model_path
    if not full_model_path.exists():
        raise FileNotFoundError(
            f"Pretrained ONNX model missing at {full_model_path}."
        )
    model = onnx.load(str(full_model_path))
    penultimate_name = "472"
    found = any(
        n.op_type == "Gemm" and penultimate_name in n.input
        for n in model.graph.node
    )
    if not found:
        raise RuntimeError(
            f"Could not locate expected penultimate tensor '{penultimate_name}' in ONNX graph."
        )
    # Remove final classifier Gemm node and expose tensor '472' directly as model output
    kept_nodes = [
        n for n in model.graph.node
        if not (n.op_type == "Gemm" and penultimate_name in n.input)
    ]
    del model.graph.node[:]
    model.graph.node.extend(kept_nodes)
    del model.graph.output[:]
    model.graph.output.append(
        onnx.helper.make_tensor_value_info(
            penultimate_name,
            onnx.TensorProto.FLOAT,
            ["batch", 1280],
        )
    )
    onnx.save(model, str(embed_model_path))
    return embed_model_path


class ClassicalImageDescriptor:
    """384-D classical descriptor: HSV color histogram (256-D) + 4x4 Sobel edge histogram (128-D)."""

    dim = 384

    def extract(self, img: Image.Image) -> np.ndarray:
        resized = img.resize((224, 224), Image.Resampling.BILINEAR)

        # 1. HSV color histogram: 16 (H) x 4 (S) x 4 (V) = 256 dims
        hsv = np.asarray(resized.convert("HSV"), dtype=np.uint8)
        h = (hsv[:, :, 0].astype(np.int32) * 16) // 256
        s = (hsv[:, :, 1].astype(np.int32) * 4) // 256
        v = (hsv[:, :, 2].astype(np.int32) * 4) // 256
        bins = (h * 16) + (s * 4) + v
        color_hist = np.bincount(bins.ravel(), minlength=256).astype(np.float32)
        color_hist = l2_normalize(np.sqrt(color_hist + 1e-12))

        # 2. Spatial Sobel gradient orientation histogram (4x4 grid x 8 bins = 128 dims)
        gray = np.asarray(resized.convert("L"), dtype=np.float32) / 255.0
        gx = np.zeros_like(gray)
        gy = np.zeros_like(gray)
        gx[:, 1:-1] = gray[:, 2:] - gray[:, :-2]
        gy[1:-1, :] = gray[2:, :] - gray[:-2, :]
        mag = np.sqrt(gx * gx + gy * gy)
        ang = (np.arctan2(gy, gx) + np.pi) % (2.0 * np.pi)
        ang_bin = np.clip((ang / (2.0 * np.pi) * 8).astype(np.int32), 0, 7)

        edge_feats: list[np.ndarray] = []
        cell = 224 // 4
        for gy_i in range(4):
            for gx_i in range(4):
                c_mag = mag[gy_i * cell:(gy_i + 1) * cell, gx_i * cell:(gx_i + 1) * cell].ravel()
                c_bin = ang_bin[gy_i * cell:(gy_i + 1) * cell, gx_i * cell:(gx_i + 1) * cell].ravel()
                hist = np.bincount(c_bin, weights=c_mag, minlength=8).astype(np.float32)
                edge_feats.append(hist)
        edge_vec = l2_normalize(np.concatenate(edge_feats))

        # Concatenate balanced color (0.5) + edge/structure (0.5) and L2 normalize
        return l2_normalize(np.concatenate([0.55 * color_hist, 0.83 * edge_vec]))


class OnnxMobileNetV2Embedder:
    """1280-D deep semantic image embeddings via pretrained MobileNetV2-12 (ONNX Runtime CPU)."""

    dim = 1280

    def __init__(self, embed_model_path: Path, *, mode: str = "aspect_pad") -> None:
        if mode not in ("aspect_pad", "center_crop"):
            raise ValueError("mode must be 'aspect_pad' or 'center_crop'")
        self.mode = mode
        self.embed_model_path = embed_model_path
        self.session = ort.InferenceSession(
            str(embed_model_path),
            providers=["CPUExecutionProvider"],
        )
        self.input_name = self.session.get_inputs()[0].name
        self.output_name = self.session.get_outputs()[0].name

    def _preprocess(self, img: Image.Image) -> np.ndarray:
        if self.mode == "aspect_pad":
            # Preserves entire artifact/inscription without cropping
            w, h = img.size
            scale = 224.0 / max(w, h)
            nw, nh = max(1, int(round(w * scale))), max(1, int(round(h * scale)))
            resized = img.resize((nw, nh), Image.Resampling.BILINEAR)
            canvas = Image.new("RGB", (224, 224), MUSEUM_PAD_RGB)
            canvas.paste(resized, ((224 - nw) // 2, (224 - nh) // 2))
            proc = canvas
        else:
            # Standard ImageNet resize shorter side 256 -> center crop 224x224
            w, h = img.size
            scale = 256.0 / min(w, h)
            nw, nh = max(224, int(round(w * scale))), max(224, int(round(h * scale)))
            resized = img.resize((nw, nh), Image.Resampling.BILINEAR)
            left = (nw - 224) // 2
            top = (nh - 224) // 2
            proc = resized.crop((left, top, left + 224, top + 224))

        arr = np.asarray(proc, dtype=np.float32) / 255.0
        arr = (arr - IMAGENET_MEAN) / IMAGENET_STD
        # HWC -> NCHW
        arr = np.transpose(arr, (2, 0, 1))[np.newaxis, :, :, :]
        return arr.astype(np.float32)

    def extract(self, img: Image.Image) -> np.ndarray:
        blob = self._preprocess(img)
        raw_out = self.session.run([self.output_name], {self.input_name: blob})[0]
        vec = raw_out.reshape(-1).astype(np.float32)
        return l2_normalize(vec)
