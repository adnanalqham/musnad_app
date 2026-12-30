/// Determines whether a documentary image must be rendered inside a museum
/// archival plinth with BoxFit.contain (never cropping tall artifacts, plaques,
/// or wide sculptural friezes!).
bool shouldUseMuseumContain({
  int? width,
  int? height,
  bool forceContain = false,
  double? slotAspectRatio,
}) {
  if (forceContain) return true;
  if (width == null || height == null || height == 0) return false;
  final ar = width / height;
  // Tall portrait museum artifacts or ultra-wide friezes must never be cropped
  if (ar < 0.92 || ar > 2.15) return true;
  if (slotAspectRatio != null && slotAspectRatio > 1.2 && ar < 1.05) {
    return true;
  }
  return false;
}
