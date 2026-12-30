"""Arabic, English, and Old South Arabian (Musnad) text preprocessing.

Design principles (academic heritage corpus):
- Preserve archaeological proper nouns and historical terminology without
  destructive stemming that could conflate distinct entities.
- Normalize only non-semantic orthographic variants in Arabic (tashkeel,
  tatweel, Alef hamza variants, Alef maqsura, and optional final Ta Marbuta).
- Remove question/function stopwords ONLY for retrieval tokenization, never
  altering displayed text or citations.
- Keep Unicode Old South Arabian (U+10A60-U+10A7F) glyphs intact.
- Preserve alphanumeric inscription codes (e.g. FITZ-SAB-01, MET-327483).
"""

from __future__ import annotations

import re
from dataclasses import dataclass

ARABIC_CHAR_RE = re.compile(r"[\u0600-\u06FF]")
LATIN_CHAR_RE = re.compile(r"[A-Za-z]")
MUSNAD_CHAR_RE = re.compile(r"[\U00010A60-\U00010A7F]")
DIACRITICS_RE = re.compile(r"[\u064B-\u065F\u0670\u0640]")
# Exclude Arabic punctuation inside U+0600-U+06FF (، ؛ ؟ ٪ ٫ ٬) and guillemets « »
AR_PUNCT_RE = re.compile(r"[\u060C\u061B\u061F\u066A-\u066D\u06D4«»“”‘’\"'`.,;:!?()\[\]{}/\\|_+=*^~@#$%&<>]")
CODE_TOKEN_RE = re.compile(r"\b[A-Za-z]{2,6}-\d{4,6}\b|\b[A-Za-z]{2,6}-[A-Za-z]{2,8}-\d{1,3}\b")
NON_WORD_AR_RE = re.compile(r"[^\u0600-\u06FF\U00010A60-\U00010A7F0-9A-Za-z\s\-]")
WS_RE = re.compile(r"\s+")

# Careful Arabic stopwords (function & question words only — zero domain terms)
AR_STOPWORDS: frozenset[str] = frozenset({
    "ما", "ماهي", "ماهو", "من", "في", "فيه", "فيها", "عن", "على", "علي", "الى", "إلى",
    "هل", "كيف", "اين", "أين", "متى", "لماذا", "كم", "اي", "أي", "اية", "أية",
    "هذا", "هذه", "هؤلاء", "ذلك", "تلك", "الذي", "التي", "الذين", "اللواتي",
    "هو", "هي", "هم", "هن", "نحن", "انا", "أنا", "انت", "أنت",
    "او", "أو", "ام", "أم", "ثم", "بل", "لكن", "لا", "لم", "لن", "قد", "كان", "كانت", "تكون", "يكون",
    "مع", "بين", "عند", "منذ", "حتى", "قبل", "بعد", "حول", "دون", "غير", "مثل", "كل", "بعض",
    "له", "لها", "لهم", "به", "بها", "بهم", "منه", "منها", "عنه", "عنها", "اليها", "إليها", "عليه", "عليها",
    "ان", "إن", "أن", "انه", "إنها", "انها", "اذا", "إذا",
    "حدثني", "اخبرني", "أخبرني", "اريد", "أريد", "ممكن", "اشرح", "عرف", "اذكر", "اعطني", "أعطني",
    "معرفة", "معلومات", "نبذه", "نبذة", "شيء", "الفرق", "دلاله", "دلالة", "اهميه", "أهمية",
    "مرتبطه", "مرتبطة", "مرتبط", "المرتبطه", "المرتبطة", "المرتبط", "المتعلقه", "المتعلقة",
    "موجود", "موجوده", "موجودة", "اليه", "إليه", "عبر", "خلا", "خلال", "وهي", "وهو", "وفي", "ومن",
    "التى", "الذى", "بشكل", "جدا", "اكثر", "أكثر", "احد", "أحد", "اول", "أول",
})

# Keep a domain-sensitive version where "الفرق / أهمية / دلالة" are only stripped in queries,
# while document text keeps them neutral (still removed consistently by the same tokenizer).
EN_STOPWORDS: frozenset[str] = frozenset({
    "a", "an", "the", "is", "are", "was", "were", "be", "been", "being",
    "what", "who", "where", "when", "why", "how", "which", "whom", "whose",
    "of", "in", "on", "at", "to", "for", "from", "by", "with", "about", "into",
    "and", "or", "but", "if", "as", "than", "then", "so", "not", "no", "nor",
    "this", "that", "these", "those", "it", "its", "their", "his", "her", "our", "your",
    "tell", "me", "give", "show", "explain", "describe", "info", "information",
    "about", "related", "linked", "associated", "connected", "between", "difference",
    "significance", "importance", "meaning", "can", "you", "please", "find", "does",
    "did", "do", "has", "have", "had", "there", "here", "some", "any", "all",
    "also", "more", "most", "such", "only", "both", "through", "during", "before", "after",
})

# Protected heritage proper nouns (normalized without diacritics) that MUST NOT have
# leading "ال" stripped even when they start with those characters.
PROTECTED_AR_TOKENS: frozenset[str] = frozenset({
    "اليمن", "اللبان", "البرونز", "المرمر", "الاسطرلاب", "الأسطرلاب",
    "الوعل", "الثور", "القران", "القرآن",
    "الرحمانن", "المقه", "ألمقه", "الله",
})

# Carefully curated orthographic/morphological variants mapped to canonical forms ONLY
# when unambiguous inside South Arabian heritage terminology.
AR_SAFE_PREFIXES: tuple[str, ...] = ("وال", "بال", "كال", "فال", "لل", "ال")


def detect_language(text: str) -> str:
    """Detect whether text is primarily Arabic, English, Musnad, or mixed."""
    if not text or not text.strip():
        return "ar"
    has_musnad = bool(MUSNAD_CHAR_RE.search(text))
    ar_count = len(ARABIC_CHAR_RE.findall(text))
    en_count = len(LATIN_CHAR_RE.findall(text))
    if has_musnad and ar_count == 0 and en_count == 0:
        return "musnad"
    if ar_count > 0 and en_count > 0:
        # If query has an inscription code like FITZ-SAB-01 inside Arabic, treat as mixed
        return "mixed"
    if ar_count > 0:
        return "ar"
    if en_count > 0:
        return "en"
    return "musnad" if has_musnad else "ar"


def extract_codes(text: str) -> list[str]:
    """Extract museum/epigraphic catalog codes verbatim (uppercased)."""
    if not text:
        return []
    return [m.group(0).upper() for m in CODE_TOKEN_RE.finditer(text)]


def extract_musnad_segments(text: str) -> list[str]:
    """Extract contiguous Old South Arabian Unicode runs untouched."""
    if not text:
        return []
    return MUSNAD_CHAR_RE.findall(text)


def normalize_arabic_text(
    text: str,
    *,
    remove_diacritics: bool = True,
    normalize_alef: bool = True,
    normalize_ya: bool = True,
    normalize_ta_marbuta: bool = True,
    normalize_hamza_seats: bool = False,
) -> str:
    """Non-destructive Arabic orthographic normalization.

    Notice `normalize_hamza_seats=False` by default to avoid carelessly
    merging distinct letters/words; tests compare configurations empirically.
    """
    if not text:
        return ""
    s = text
    if remove_diacritics:
        s = DIACRITICS_RE.sub("", s)
    if normalize_alef:
        s = s.replace("أ", "ا").replace("إ", "ا").replace("آ", "ا").replace("ٱ", "ا")
    if normalize_ya:
        s = s.replace("ى", "ي")
    if normalize_ta_marbuta:
        # Only normalize word-final ta marbuta so interior consonants stay untouched
        s = re.sub(r"ة(?=\s|$|[^\u0600-\u06FF])", "ه", s)
    if normalize_hamza_seats:
        s = s.replace("ؤ", "و").replace("ئ", "ي")
    return s


def _light_strip_arabic_prefix(token: str) -> str:
    """Strip common definite-article prefixes conservatively without hurting proper nouns."""
    if token in PROTECTED_AR_TOKENS:
        return token
    for pref in AR_SAFE_PREFIXES:
        if token.startswith(pref) and len(token) - len(pref) >= 3:
            stem = token[len(pref):]
            if pref == "لل" and not stem.startswith("ل"):
                return stem
            if pref != "لل":
                return stem
    if token in ("الخط", "والخط", "بالخط", "للخط"):
        return "خط"
    if token in ("السد", "والسد", "بالسد", "للسد", "وسد", "وسدها", "سدها"):
        return "سد"
    return token


def _light_arabic_variant(token: str) -> str:
    """Gentle suffix/article normalization tailored for South Arabian heritage Arabic."""
    tok = _light_strip_arabic_prefix(token)
    if tok.startswith("و") and len(tok) >= 4 and tok not in ("وادي", "وديان"):
        if tok[1:] in ("سبا", "معين", "قتبان", "حضرموت", "حمير", "اوسان", "مارب", "شبام", "ظفار", "براقش", "صنعاء", "سقطري", "خط", "سد", "نقش", "مسند", "بران"):
            tok = tok[1:]
    # Gentle normalization of "ئ"/"ؤ" only for well-known heritage adjectival stems
    if tok in ("السبئي", "سبئي", "سبئيه", "سبئيين", "سبئيون", "السبئيين", "السبئيون"):
        return "سبا"
    if tok in ("حميري", "حميريه", "حميريون", "حميريين"):
        return "حمير"
    if tok in ("معيني", "معينيه", "معينيون", "معينيين"):
        return "معين"
    if tok in ("قتباني", "قتبانيه", "قتبانيون", "قتبانيين"):
        return "قتبان"
    if tok in ("حضرمي", "حضرميه", "حضارم"):
        return "حضرموت"
    if tok in ("اوساني", "اوسانيه"):
        return "اوسان"
    if tok in ("مسنديه", "مسنديين", "مسندي"):
        return "مسند"
    if tok in ("سبئيه",):
        return "سبا"
    if tok in ("معابد",):
        return "معبد"
    if tok in ("نقوش", "نقوشا", "نقشيه"):
        return "نقش"
    if tok in ("حضارات", "حضاريا"):
        return "حضاره"
    if tok in ("ممالك", "مملكه"):
        return "مملكه"
    if tok in ("مواقع",):
        return "موقع"
    if tok in ("سدود", "سدها"):
        return "سد"
    if tok in ("تماثيل",):
        return "تمثال"
    if tok in ("كتابات",):
        return "كتابه"
    if tok in ("حروف", "احرف", "أحرف"):
        return "حرف"
    return tok


def preprocess_arabic(
    text: str,
    *,
    remove_stopwords: bool = True,
    apply_light_norm: bool = True,
) -> str:
    """Return space-joined normalized Arabic tokens preserving proper names."""
    if not text:
        return ""
    s = AR_PUNCT_RE.sub(" ", text)
    s = normalize_arabic_text(
        s,
        remove_diacritics=True,
        normalize_alef=True,
        normalize_ya=True,
        normalize_ta_marbuta=True,
        normalize_hamza_seats=False,
    )
    s = NON_WORD_AR_RE.sub(" ", s)
    s = WS_RE.sub(" ", s).strip()
    if not s:
        return ""
    tokens: list[str] = []
    for raw_tok in s.split(" "):
        tok = raw_tok.strip("-")
        if not tok:
            continue
        if len(tok) == 1 and not MUSNAD_CHAR_RE.match(tok):
            continue
        tok_low = tok.lower()
        if remove_stopwords and tok_low in AR_STOPWORDS:
            continue
        if apply_light_norm and ARABIC_CHAR_RE.search(tok):
            tok_norm = _light_arabic_variant(tok)
            # Re-check stopwords after prefix stripping (e.g., "والتي" -> "تي" skipped safely)
            if remove_stopwords and tok_norm in AR_STOPWORDS:
                continue
            tokens.append(tok_norm)
        else:
            tokens.append(tok_low)
    return " ".join(tokens)


def normalize_english_text(text: str) -> str:
    """Normalize English transliteration variants without losing historical names."""
    if not text:
        return ""
    s = text.lower()
    # Unify smart apostrophes/quotes used in Semitic transliteration (Ma’in, Karib’il)
    s = s.replace("’", "'").replace("‘", "'").replace("ʿ", "'").replace("ʾ", "'")
    # Preserve standard plain spelling alongside apostrophe-stripped spelling for search recall
    s = s.replace("'", "")
    # Gentle transliteration equivalences seen in South Arabian scholarship
    s = s.replace("hadramawt", "hadhramaut").replace("hadramaut", "hadhramaut")
    s = s.replace("ma'in", "main")
    s = s.replace("sabaic", "saba sabaic").replace("sabaean", "saba sabaean")
    s = s.replace("himyarite", "himyar himyarite")
    s = s.replace("qatabanic", "qataban qatabanic")
    s = s.replace("minaic", "main minaic")
    s = s.replace("hadramitic", "hadhramaut hadramitic")
    s = s.replace("inscriptions", "inscription inscriptions")
    s = s.replace("temples", "temple temples")
    s = s.replace("kingdoms", "kingdom kingdoms")
    s = s.replace("civilizations", "civilization civilizations")
    s = s.replace("sites", "site sites")
    s = s.replace("artifacts", "artifact artifacts")
    return s


def preprocess_english(text: str, *, remove_stopwords: bool = True) -> str:
    if not text:
        return ""
    s = normalize_english_text(text)
    s = re.sub(r"[^a-z0-9\-\s]", " ", s)
    s = WS_RE.sub(" ", s).strip()
    if not s:
        return ""
    tokens: list[str] = []
    for raw_tok in s.split(" "):
        tok = raw_tok.strip("-")
        if not tok or len(tok) < 2:
            continue
        if remove_stopwords and tok in EN_STOPWORDS:
            continue
        tokens.append(tok)
    return " ".join(tokens)


@dataclass(frozen=True)
class PreprocessedQuery:
    raw: str
    language: str
    ar_text: str
    en_text: str
    codes: tuple[str, ...]
    musnad_text: str
    token_count: int
