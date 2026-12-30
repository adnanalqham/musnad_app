import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

/// Exact Phase 3 image preprocessing & validation in pure Dart.
/// Mirrors `musnad_ai_engine/src/image_features.py` (Pillow bilinear +
/// EXIF orientation + ImageNet mean/std + HWC->NCHW).
const int kMaxImageBytes = 10 * 1024 * 1024; // 10 MB
const int kModelInputSize = 224;
const List<double> kImageNetMean = [0.485, 0.456, 0.406];
const List<double> kImageNetStd = [0.229, 0.224, 0.225];
// Neutral museum plinth RGB used for aspect_pad (no cropping).
const int kMuseumPadR = 233;
const int kMuseumPadG = 226;
const int kMuseumPadB = 212;

class InvalidImageInputException implements Exception {
  const InvalidImageInputException(this.messageAr, this.messageEn);
  final String messageAr;
  final String messageEn;

  @override
  String toString() => messageEn;
}

class PreprocessedImage {
  const PreprocessedImage({
    required this.tensor,
    required this.width,
    required this.height,
  });

  /// Contiguous NCHW float32 tensor of shape `[1, 3, 224, 224]`.
  final Float32List tensor;
  final int width;
  final int height;
}

/// Decodes, validates format (JPEG/PNG/WebP) & size (<=10 MB), applies EXIF
/// orientation, and returns a normalized RGB [img.Image].
img.Image decodeValidatedImage(Uint8List bytes) {
  if (bytes.isEmpty) {
    throw const InvalidImageInputException(
      'ملف الصورة فارغ.',
      'Uploaded image file is empty.',
    );
  }
  if (bytes.length > kMaxImageBytes) {
    throw const InvalidImageInputException(
      'حجم الصورة يتجاوز الحد الأقصى المسموح به (10 ميجابايت).',
      'Image exceeds maximum allowed size of 10 MB.',
    );
  }

  final decoder = img.findDecoderForData(bytes);
  if (decoder is! img.JpegDecoder &&
      decoder is! img.PngDecoder &&
      decoder is! img.WebPDecoder) {
    throw const InvalidImageInputException(
      'صيغة الصورة غير مدعومة. الصيغ المدعومة هي JPEG وPNG وWebP فقط.',
      'Unsupported image format. Only JPEG, PNG, and WebP are permitted.',
    );
  }

  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (_) {
    decoded = null;
  }
  if (decoded == null || decoded.width <= 0 || decoded.height <= 0) {
    throw const InvalidImageInputException(
      'تعذّر قراءة بيانات الصورة أو أنها تالفة.',
      'Could not decode image bytes; file may be corrupted.',
    );
  }

  final oriented = img.bakeOrientation(decoded);
  if (oriented.numChannels != 3) {
    return oriented.convert(numChannels: 3);
  }
  return oriented;
}

/// Resizes an image to `224x224` using the exact Phase 3 strategy:
/// - `aspect_pad`: preserves entire artifact/inscription on neutral plinth RGB `(233,226,212)`
/// - `center_crop`: ImageNet resize shorter side 256 -> center crop `224x224`
img.Image prepareModelCanvas(img.Image src, {required String mode}) {
  final w = src.width;
  final h = src.height;
  if (mode == 'aspect_pad') {
    final scale = kModelInputSize / math.max(w, h);
    final nw = math.max(1, (w * scale).round());
    final nh = math.max(1, (h * scale).round());
    final resized = img.copyResize(
      src,
      width: nw,
      height: nh,
      interpolation: img.Interpolation.linear,
    );
    final canvas = img.Image(width: kModelInputSize, height: kModelInputSize);
    img.fill(canvas, color: img.ColorRgb8(kMuseumPadR, kMuseumPadG, kMuseumPadB));
    img.compositeImage(
      canvas,
      resized,
      dstX: (kModelInputSize - nw) ~/ 2,
      dstY: (kModelInputSize - nh) ~/ 2,
    );
    return canvas;
  }

  if (mode == 'center_crop') {
    final scale = 256.0 / math.min(w, h);
    final nw = math.max(kModelInputSize, (w * scale).round());
    final nh = math.max(kModelInputSize, (h * scale).round());
    final resized = img.copyResize(
      src,
      width: nw,
      height: nh,
      interpolation: img.Interpolation.linear,
    );
    final left = (nw - kModelInputSize) ~/ 2;
    final top = (nh - kModelInputSize) ~/ 2;
    return img.copyCrop(
      resized,
      x: left,
      y: top,
      width: kModelInputSize,
      height: kModelInputSize,
    );
  }

  throw ArgumentError("mode must be 'aspect_pad' or 'center_crop'");
}

/// Converts a `224x224` RGB image to ImageNet-normalized NCHW float32 tensor.
Float32List imageToNchwTensor(img.Image proc) {
  const hw = kModelInputSize * kModelInputSize;
  final tensor = Float32List(3 * hw);
  final meanR = kImageNetMean[0];
  final meanG = kImageNetMean[1];
  final meanB = kImageNetMean[2];
  final invStdR = 1.0 / kImageNetStd[0];
  final invStdG = 1.0 / kImageNetStd[1];
  final invStdB = 1.0 / kImageNetStd[2];
  const inv255 = 1.0 / 255.0;

  var idx = 0;
  for (var y = 0; y < kModelInputSize; y++) {
    for (var x = 0; x < kModelInputSize; x++) {
      final p = proc.getPixel(x, y);
      tensor[idx] = (p.r.toDouble() * inv255 - meanR) * invStdR;
      tensor[hw + idx] = (p.g.toDouble() * inv255 - meanG) * invStdG;
      tensor[2 * hw + idx] = (p.b.toDouble() * inv255 - meanB) * invStdB;
      idx++;
    }
  }
  return tensor;
}

/// Isolate-safe entry point: decode, validate, orient, resize/crop/pad, normalize.
PreprocessedImage preprocessBytesForMobileNet({
  required Uint8List bytes,
  required String mode,
}) {
  final rgb = decodeValidatedImage(bytes);
  final proc = prepareModelCanvas(rgb, mode: mode);
  final tensor = imageToNchwTensor(proc);
  return PreprocessedImage(
    tensor: tensor,
    width: rgb.width,
    height: rgb.height,
  );
}

/// In-place L2 normalization returning a new Float32List (zeros if norm <= 1e-12).
Float32List l2NormalizeFloat32(List<double> vec) {
  var normSq = 0.0;
  for (final v in vec) {
    normSq += v * v;
  }
  final out = Float32List(vec.length);
  final norm = math.sqrt(normSq);
  if (norm <= 1e-12) return out;
  final inv = 1.0 / norm;
  for (var i = 0; i < vec.length; i++) {
    out[i] = vec[i] * inv;
  }
  return out;
}
