import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;
import 'image_preprocessor.dart';

/// Pure-Dart port of `ClassicalImageDescriptor` (384-D) from Phase 3:
/// - HSV color histogram: 16 (H) x 4 (S) x 4 (V) = 256-D (sqrt + L2-norm, weight 0.55)
/// - 4x4 spatial Sobel gradient orientation grid (8 bins) = 128-D (L2-norm, weight 0.83)
/// Matches Pillow `convert("HSV")` and `convert("L")` integer conventions.
class ClassicalDescriptorResult {
  const ClassicalDescriptorResult({
    required this.vector,
    required this.width,
    required this.height,
  });

  final Float32List vector;
  final int width;
  final int height;
}

/// Isolate-safe entry point extracting the 384-D classical descriptor from raw image bytes.
ClassicalDescriptorResult extractClassicalFromBytes(Uint8List bytes) {
  final rgb = decodeValidatedImage(bytes);
  final vec = extractClassicalDescriptor(rgb);
  return ClassicalDescriptorResult(
    vector: vec,
    width: rgb.width,
    height: rgb.height,
  );
}

/// Extracts the L2-normalized 384-D classical descriptor from an RGB [img.Image].
Float32List extractClassicalDescriptor(img.Image rgb) {
  const size = kModelInputSize; // 224
  final resized = img.copyResize(
    rgb,
    width: size,
    height: size,
    interpolation: img.Interpolation.linear,
  );

  // 1. HSV color histogram (Pillow uint8 HSV 0..255 scaling)
  final colorHist = Float64List(256);
  final gray = Float32List(size * size);

  for (var y = 0; y < size; y++) {
    final rowOffset = y * size;
    for (var x = 0; x < size; x++) {
      final p = resized.getPixel(x, y);
      final r = p.r.toInt().clamp(0, 255);
      final g = p.g.toInt().clamp(0, 255);
      final b = p.b.toInt().clamp(0, 255);

      // Pillow convert("HSV"): integer-quantized H,S,V in [0,255]
      final maxc = math.max(r, math.max(g, b));
      final minc = math.min(r, math.min(g, b));
      final v = maxc;
      int h = 0;
      int s = 0;
      final delta = maxc - minc;
      if (delta > 0) {
        s = (delta * 255) ~/ maxc;
        double hf;
        if (r == maxc) {
          hf = (g - b) / delta;
        } else if (g == maxc) {
          hf = 2.0 + (b - r) / delta;
        } else {
          hf = 4.0 + (r - g) / delta;
        }
        hf *= 255.0 / 6.0;
        if (hf < 0) hf += 255.0;
        h = hf.floor().clamp(0, 255);
      }

      final hb = (h * 16) ~/ 256;
      final sb = (s * 4) ~/ 256;
      final vb = (v * 4) ~/ 256;
      colorHist[hb * 16 + sb * 4 + vb] += 1.0;

      // Pillow convert("L"): ITU-R 601-2 luma transform
      final luma = ((r * 299 + g * 587 + b * 114 + 500) ~/ 1000).clamp(0, 255);
      gray[rowOffset + x] = luma / 255.0;
    }
  }

  for (var i = 0; i < 256; i++) {
    colorHist[i] = math.sqrt(colorHist[i] + 1e-12);
  }
  final colorNorm = l2NormalizeFloat32(colorHist);

  // 2. Spatial Sobel gradient orientation histogram (4x4 grid x 8 bins = 128-D)
  final mag = Float32List(size * size);
  final angBin = Uint8List(size * size);
  const twoPi = 2.0 * math.pi;

  for (var y = 0; y < size; y++) {
    final row = y * size;
    for (var x = 0; x < size; x++) {
      final gx = (x > 0 && x < size - 1) ? (gray[row + x + 1] - gray[row + x - 1]) : 0.0;
      final gy = (y > 0 && y < size - 1) ? (gray[row + size + x] - gray[row - size + x]) : 0.0;
      final idx = row + x;
      mag[idx] = math.sqrt(gx * gx + gy * gy);
      var ang = math.atan2(gy, gx) + math.pi;
      if (ang >= twoPi) ang -= twoPi;
      if (ang < 0) ang += twoPi;
      angBin[idx] = ((ang / twoPi) * 8.0).floor().clamp(0, 7);
    }
  }

  final edgeRaw = Float64List(128);
  const cell = size ~/ 4; // 56
  for (var gyI = 0; gyI < 4; gyI++) {
    for (var gxI = 0; gxI < 4; gxI++) {
      final featBase = (gyI * 4 + gxI) * 8;
      final yStart = gyI * cell;
      final xStart = gxI * cell;
      for (var dy = 0; dy < cell; dy++) {
        final row = (yStart + dy) * size;
        for (var dx = 0; dx < cell; dx++) {
          final idx = row + xStart + dx;
          edgeRaw[featBase + angBin[idx]] += mag[idx];
        }
      }
    }
  }
  final edgeNorm = l2NormalizeFloat32(edgeRaw);

  final combined = Float64List(384);
  for (var i = 0; i < 256; i++) {
    combined[i] = 0.55 * colorNorm[i];
  }
  for (var i = 0; i < 128; i++) {
    combined[256 + i] = 0.83 * edgeNorm[i];
  }
  return l2NormalizeFloat32(combined);
}
