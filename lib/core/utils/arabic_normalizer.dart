/// Normalizes Arabic/English text identically to tools/build_musnad_data.py
/// so offline queries match regardless of diacritics or hamza/ta-marbuta forms.
String normalizeSearchText(String input) {
  var s = input.trim().toLowerCase();
  s = s.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');
  s = s
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ٱ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
  return s.replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// Checks if query contains Old South Arabian (Musnad) characters U+10A60–U+10A7F.
bool containsMusnadChars(String input) {
  return input.runes.any((r) => r >= 0x10A60 && r <= 0x10A7F);
}
