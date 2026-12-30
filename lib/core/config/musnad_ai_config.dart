/// On-device configuration constants for MUSNAD AI.
/// All inference and retrieval run 100% locally on the device with zero
/// network requests, zero server URLs, and zero external APIs.
abstract final class MusnadAiConfig {
  static const int maxUploadBytes = 10 * 1024 * 1024; // 10 MB

  /// Supported visual matching methods matching Phase 3 reference engine.
  static const String methodCrop = 'mobilenetv2_crop';
  static const String methodPad = 'mobilenetv2_pad';
  static const String methodClassical = 'classical';
}
