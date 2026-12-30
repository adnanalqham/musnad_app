/// Pure-Dart port of `musnad_ai_engine/src/text_preprocessing.py`.
/// Matches Python's Arabic, English, and Old South Arabian (Musnad) tokenization,
/// stopwords, protected proper nouns, and light morphological normalization verbatim.
library;

final RegExp _arabicCharRe = RegExp(r'[\u0600-\u06FF]');
final RegExp _latinCharRe = RegExp(r'[A-Za-z]');
// Surrogate-pair aware Unicode regex for Old South Arabian (U+10A60-U+10A7F)
final RegExp _musnadCharRe = RegExp(r'[\u{10A60}-\u{10A7F}]', unicode: true);
final RegExp _diacriticsRe = RegExp(r'[\u064B-\u065F\u0670\u0640]');
final RegExp _arPunctRe = RegExp(
  r'[\u060C\u061B\u061F\u066A-\u066D\u06D4«»“”‘’"'
  r"'`.,;:!?()\[\]{}/\\|_+=*^~@#$%&<>]",
);
final RegExp _codeTokenRe = RegExp(
  r'\b[A-Za-z]{2,6}-\d{4,6}\b|\b[A-Za-z]{2,6}-[A-Za-z]{2,8}-\d{1,3}\b',
);
final RegExp _nonWordArRe = RegExp(
  r'[^\u0600-\u06FF\u{10A60}-\u{10A7F}0-9A-Za-z\s\-]',
  unicode: true,
);
final RegExp _enNonWordRe = RegExp(r'[^a-z0-9\-\s]');
final RegExp _wsRe = RegExp(r'\s+');
final RegExp _taMarbutaEndRe = RegExp(r'ة(?=\s|$|[^\u0600-\u06FF])');

const Set<String> arStopwords = {
  'ما', 'ماهي', 'ماهو', 'من', 'في', 'فيه', 'فيها', 'عن', 'على', 'علي', 'الى', 'إلى',
  'هل', 'كيف', 'اين', 'أين', 'متى', 'لماذا', 'كم', 'اي', 'أي', 'اية', 'أية',
  'هذا', 'هذه', 'هؤلاء', 'ذلك', 'تلك', 'الذي', 'التي', 'الذين', 'اللواتي',
  'هو', 'هي', 'هم', 'هن', 'نحن', 'انا', 'أنا', 'انت', 'أنت',
  'او', 'أو', 'ام', 'أم', 'ثم', 'بل', 'لكن', 'لا', 'لم', 'لن', 'قد', 'كان', 'كانت', 'تكون', 'يكون',
  'مع', 'بين', 'عند', 'منذ', 'حتى', 'قبل', 'بعد', 'حول', 'دون', 'غير', 'مثل', 'كل', 'بعض',
  'له', 'لها', 'لهم', 'به', 'بها', 'بهم', 'منه', 'منها', 'عنه', 'عنها', 'اليها', 'إليها', 'عليه', 'عليها',
  'ان', 'إن', 'أن', 'انه', 'إنها', 'انها', 'اذا', 'إذا',
  'حدثني', 'اخبرني', 'أخبرني', 'اريد', 'أريد', 'ممكن', 'اشرح', 'عرف', 'اذكر', 'اعطني', 'أعطني',
  'معرفة', 'معلومات', 'نبذه', 'نبذة', 'شيء', 'الفرق', 'دلاله', 'دلالة', 'اهميه', 'أهمية',
  'مرتبطه', 'مرتبطة', 'مرتبط', 'المرتبطه', 'المرتبطة', 'المرتبط', 'المتعلقه', 'المتعلقة',
  'موجود', 'موجوده', 'موجودة', 'اليه', 'إليه', 'عبر', 'خلا', 'خلال', 'وهي', 'وهو', 'وفي', 'ومن',
  'التى', 'الذى', 'بشكل', 'جدا', 'اكثر', 'أكثر', 'احد', 'أحد', 'اول', 'أول',
};

const Set<String> enStopwords = {
  'a', 'an', 'the', 'is', 'are', 'was', 'were', 'be', 'been', 'being',
  'what', 'who', 'where', 'when', 'why', 'how', 'which', 'whom', 'whose',
  'of', 'in', 'on', 'at', 'to', 'for', 'from', 'by', 'with', 'about', 'into',
  'and', 'or', 'but', 'if', 'as', 'than', 'then', 'so', 'not', 'no', 'nor',
  'this', 'that', 'these', 'those', 'it', 'its', 'their', 'his', 'her', 'our', 'your',
  'tell', 'me', 'give', 'show', 'explain', 'describe', 'info', 'information',
  'related', 'linked', 'associated', 'connected', 'between', 'difference',
  'significance', 'importance', 'meaning', 'can', 'you', 'please', 'find', 'does',
  'did', 'do', 'has', 'have', 'had', 'there', 'here', 'some', 'any', 'all',
  'also', 'more', 'most', 'such', 'only', 'both', 'through', 'during', 'before', 'after',
};

const Set<String> protectedArTokens = {
  'اليمن', 'اللبان', 'البرونز', 'المرمر', 'الاسطرلاب', 'الأسطرلاب',
  'الوعل', 'الثور', 'القران', 'القرآن',
  'الرحمانن', 'المقه', 'ألمقه', 'الله',
};

const List<String> _arSafePrefixes = ['وال', 'بال', 'كال', 'فال', 'لل', 'ال'];

const Set<String> _waStripWhitelist = {
  'سبا', 'معين', 'قتبان', 'حضرموت', 'حمير', 'اوسان', 'مارب', 'شبام',
  'ظفار', 'براقش', 'صنعاء', 'سقطري', 'خط', 'سد', 'نقش', 'مسند', 'بران',
};

String detectLanguage(String text) {
  if (text.trim().isEmpty) return 'ar';
  final hasMusnad = _musnadCharRe.hasMatch(text);
  final arCount = _arabicCharRe.allMatches(text).length;
  final enCount = _latinCharRe.allMatches(text).length;
  if (hasMusnad && arCount == 0 && enCount == 0) return 'musnad';
  if (arCount > 0 && enCount > 0) return 'mixed';
  if (arCount > 0) return 'ar';
  if (enCount > 0) return 'en';
  return hasMusnad ? 'musnad' : 'ar';
}

List<String> extractCodes(String text) {
  if (text.isEmpty) return const [];
  return _codeTokenRe
      .allMatches(text)
      .map((m) => m.group(0)!.toUpperCase())
      .toList();
}

bool hasMusnadChars(String text) => _musnadCharRe.hasMatch(text);

List<String> extractMusnadParts(String text) {
  final sb = StringBuffer();
  for (final rune in text.runes) {
    if ((rune >= 0x10A60 && rune <= 0x10A7F) || rune == 0x20) {
      sb.writeCharCode(rune);
    }
  }
  return sb
      .toString()
      .split(' ')
      .where((p) => p.isNotEmpty)
      .toList();
}

String normalizeArabicText(
  String text, {
  bool removeDiacritics = true,
  bool normalizeAlef = true,
  bool normalizeYa = true,
  bool normalizeTaMarbuta = true,
  bool normalizeHamzaSeats = false,
}) {
  if (text.isEmpty) return '';
  var s = text;
  if (removeDiacritics) s = s.replaceAll(_diacriticsRe, '');
  if (normalizeAlef) {
    s = s
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا');
  }
  if (normalizeYa) s = s.replaceAll('ى', 'ي');
  if (normalizeTaMarbuta) s = s.replaceAll(_taMarbutaEndRe, 'ه');
  if (normalizeHamzaSeats) {
    s = s.replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  }
  return s;
}

String _lightStripArabicPrefix(String token) {
  if (protectedArTokens.contains(token)) return token;
  for (final pref in _arSafePrefixes) {
    if (token.startsWith(pref) && token.length - pref.length >= 3) {
      final stem = token.substring(pref.length);
      if (pref == 'لل' && !stem.startsWith('ل')) return stem;
      if (pref != 'لل') return stem;
    }
  }
  if (token == 'الخط' || token == 'والخط' || token == 'بالخط' || token == 'للخط') {
    return 'خط';
  }
  if (token == 'السد' ||
      token == 'والسد' ||
      token == 'بالسد' ||
      token == 'للسد' ||
      token == 'وسد' ||
      token == 'وسدها' ||
      token == 'سدها') {
    return 'سد';
  }
  return token;
}

String _lightArabicVariant(String token) {
  var tok = _lightStripArabicPrefix(token);
  if (tok.startsWith('و') && tok.length >= 4 && tok != 'وادي' && tok != 'وديان') {
    final rest = tok.substring(1);
    if (_waStripWhitelist.contains(rest)) tok = rest;
  }
  return switch (tok) {
    'السبئي' || 'سبئي' || 'سبئيه' || 'سبئيين' || 'سبئيون' || 'السبئيين' || 'السبئيون' => 'سبا',
    'حميري' || 'حميريه' || 'حميريون' || 'حميريين' => 'حمير',
    'معيني' || 'معينيه' || 'معينيون' || 'معينيين' => 'معين',
    'قتباني' || 'قتبانيه' || 'قتبانيون' || 'قتبانيين' => 'قتبان',
    'حضرمي' || 'حضرميه' || 'حضارم' => 'حضرموت',
    'اوساني' || 'اوسانيه' => 'اوسان',
    'مسنديه' || 'مسنديين' || 'مسندي' => 'مسند',
    'معابد' => 'معبد',
    'نقوش' || 'نقوشا' || 'نقشيه' => 'نقش',
    'حضارات' || 'حضاريا' => 'حضاره',
    'ممالك' || 'مملكه' => 'مملكه',
    'مواقع' => 'موقع',
    'سدود' || 'سدها' => 'سد',
    'تماثيل' => 'تمثال',
    'كتابات' => 'كتابه',
    'حروف' || 'احرف' || 'أحرف' => 'حرف',
    _ => tok,
  };
}

String _trimHyphens(String s) {
  var start = 0;
  var end = s.length;
  while (start < end && s.codeUnitAt(start) == 0x2D) {
    start++;
  }
  while (end > start && s.codeUnitAt(end - 1) == 0x2D) {
    end--;
  }
  return s.substring(start, end);
}

String preprocessArabic(
  String text, {
  bool removeStopwords = true,
  bool applyLightNorm = true,
}) {
  if (text.isEmpty) return '';
  var s = text.replaceAll(_arPunctRe, ' ');
  s = normalizeArabicText(s);
  s = s.replaceAll(_nonWordArRe, ' ');
  s = s.replaceAll(_wsRe, ' ').trim();
  if (s.isEmpty) return '';

  final out = <String>[];
  for (final rawTok in s.split(' ')) {
    final tok = _trimHyphens(rawTok);
    if (tok.isEmpty) continue;
    final runes = tok.runes;
    if (runes.length == 1) {
      final r = runes.first;
      if (!(r >= 0x10A60 && r <= 0x10A7F)) continue;
    }
    final tokLow = tok.toLowerCase();
    if (removeStopwords && arStopwords.contains(tokLow)) continue;
    if (applyLightNorm && _arabicCharRe.hasMatch(tok)) {
      final tokNorm = _lightArabicVariant(tok);
      if (removeStopwords && arStopwords.contains(tokNorm)) continue;
      out.add(tokNorm);
    } else {
      out.add(tokLow);
    }
  }
  return out.join(' ');
}

String normalizeEnglishText(String text) {
  if (text.isEmpty) return '';
  var s = text.toLowerCase();
  s = s
      .replaceAll('’', "'")
      .replaceAll('‘', "'")
      .replaceAll('ʿ', "'")
      .replaceAll('ʾ', "'");
  s = s.replaceAll("'", '');
  s = s.replaceAll('hadramawt', 'hadhramaut').replaceAll('hadramaut', 'hadhramaut');
  s = s.replaceAll("ma'in", 'main');
  s = s.replaceAll('sabaic', 'saba sabaic').replaceAll('sabaean', 'saba sabaean');
  s = s.replaceAll('himyarite', 'himyar himyarite');
  s = s.replaceAll('qatabanic', 'qataban qatabanic');
  s = s.replaceAll('minaic', 'main minaic');
  s = s.replaceAll('hadramitic', 'hadhramaut hadramitic');
  s = s.replaceAll('inscriptions', 'inscription inscriptions');
  s = s.replaceAll('temples', 'temple temples');
  s = s.replaceAll('kingdoms', 'kingdom kingdoms');
  s = s.replaceAll('civilizations', 'civilization civilizations');
  s = s.replaceAll('sites', 'site sites');
  s = s.replaceAll('artifacts', 'artifact artifacts');
  return s;
}

String preprocessEnglish(String text, {bool removeStopwords = true}) {
  if (text.isEmpty) return '';
  var s = normalizeEnglishText(text);
  s = s.replaceAll(_enNonWordRe, ' ');
  s = s.replaceAll(_wsRe, ' ').trim();
  if (s.isEmpty) return '';

  final out = <String>[];
  for (final rawTok in s.split(' ')) {
    final tok = _trimHyphens(rawTok);
    if (tok.length < 2) continue;
    if (removeStopwords && enStopwords.contains(tok)) continue;
    out.add(tok);
  }
  return out.join(' ');
}
