import '../models/resident.dart';

/// Parser heuristik untuk teks OCR KK. Semua hasil harus diperiksa manusia.
class ResidentParser {
  ResidentParser._();

  static final RegExp _nikPattern = RegExp(r'\d{16}');
  static final RegExp _datePattern = RegExp(
    r'\b(\d{1,2})[./-](\d{1,2})[./-](\d{4})\b',
  );
  static final RegExp _sexPattern = RegExp(r'\b(laki\s*[- ]?\s*laki|perempuan)\b', caseSensitive: false);
  static final RegExp _nameLabelPattern = RegExp(
    r"(?:^|\n)\s*Nama\s*[:\-]\s*([A-Z][A-Z .'-]{1,50})",
    caseSensitive: false,
  );
  static final RegExp _alphaTokenPattern = RegExp(r"[A-Za-zÀ-ÿ.'-]+");
  static const Set<String> _nonNameWords = {
    'NIK', 'NAMA', 'NO', 'KELAMIN', 'LAKI', 'LAKI-LAKI', 'PEREMPUAN',
    'TEMPAT', 'TANGGAL', 'LAHIR', 'AGAMA', 'STATUS', 'PERKAWINAN',
    'PEKERJAAN', 'PENDIDIKAN', 'ALAMAT', 'KECAMATAN', 'KABUPATEN',
  };

  static List<Resident> parse(String rawText) {
    final text = rawText.replaceAll('\r', '');
    final lines = text.split('\n').map((line) => line.trim()).toList();
    final matches = _nikPattern.allMatches(text).toList();
    final seen = <String>{};
    final people = <Resident>[];

    for (final match in matches) {
      if (!_isStandalone(text, match)) continue;
      final nik = match.group(0)!;
      if (!_hasValidProvince(nik)) continue;
      if (!seen.add(nik)) continue;

      final lineIndex = _lineIndexAt(text, lines, match.start);
      final nextStart = _nextNikStart(matches, match.start, text.length);
      final record = text.substring(match.end, nextStart);
      final currentLine = lines[lineIndex];
      final afterNikOnLine = match.end - _lineStart(text, lineIndex);
      final name = _extractName(record, currentLine, afterNikOnLine);
      final dateMatch = _datePattern.firstMatch(record);
      final sexMatch = _sexPattern.firstMatch(record);

      people.add(Resident(
        nama: name,
        nik: nik,
        jenisKelamin: _normalizeSex(sexMatch?.group(0) ?? ''),
        tempatLahir: '',
        tanggalLahir: dateMatch == null ? '' : _normalizeDate(dateMatch),
      ));
    }
    return people;
  }

  static int _nextNikStart(List<RegExpMatch> matches, int currentStart, int fallback) {
    for (final candidate in matches) {
      if (candidate.start > currentStart) return candidate.start;
    }
    return fallback;
  }

  static int _lineIndexAt(String text, List<String> lines, int offset) {
    final prefix = text.substring(0, offset);
    return '\n'.allMatches(prefix).length.clamp(0, lines.length - 1);
  }

  static int _lineStart(String text, int lineIndex) {
    var start = 0;
    for (var i = 0; i < lineIndex; i++) {
      final next = text.indexOf('\n', start);
      if (next < 0) return start;
      start = next + 1;
    }
    return start;
  }

  /// NIK harus berdiri sendiri: tidak boleh ada digit di kiri atau kanan.
  static bool _isStandalone(String text, RegExpMatch match) {
    if (match.start > 0) {
          final before = text[match.start - 1];
          final code = before.codeUnitAt(0);
          if (code >= 0x30 && code <= 0x39) return false;
        }
        if (match.end < text.length) {
          final after = text[match.end];
          final code = after.codeUnitAt(0);
          if (code >= 0x30 && code <= 0x39) return false;
        }
    return true;
  }

  /// Dua digit awal adalah kode provinsi, harus berada pada rentang 11-94.
  static bool _hasValidProvince(String nik) {
    if (nik.length < 2) return false;
    final code = int.tryParse(nik.substring(0, 2));
    return code != null && code >= 11 && code <= 94;
  }

  static String _extractName(String context, String line, int afterNik) {
    final labeled = _nameLabelPattern.firstMatch(context);
    if (labeled != null) {
      return _cleanName(labeled.group(1)!.split(RegExp(r'\s{2,}|\t|,')).first);
    }

    final remainder = afterNik < line.length ? line.substring(afterNik) : '';
    final beforeDate = remainder.split(_datePattern).first;
    final tokens = _alphaTokenPattern
        .allMatches(beforeDate)
        .map((m) => m.group(0)!.trim())
        .where((word) => word.length > 1 && !_nonNameWords.contains(word.toUpperCase()))
        .toList();
    if (tokens.isNotEmpty) return tokens.take(2).join(' ').toUpperCase();

    // Jika OCR memisahkan NIK dan Nama ke baris berbeda, ambil baris teks terdekat.
    final candidates = context.split('\n').map(_cleanName).where((value) => value.isNotEmpty).toList();
    for (final candidate in candidates.reversed) {
      if (_alphaTokenPattern.allMatches(candidate).length >= 2 &&
          !_nonNameWords.contains(candidate.toUpperCase())) {
        return candidate;
      }
    }
    return '';
  }

  static String _cleanName(String input) {
    final words = _alphaTokenPattern
        .allMatches(input)
        .map((match) => match.group(0)!.trim())
        .where((word) => word.length > 1 && !_nonNameWords.contains(word.toUpperCase()))
        .toList();
    return words.join(' ').toUpperCase();
  }

  static String _normalizeSex(String value) {
    final lower = value.toLowerCase().replaceAll(RegExp(r'[\s-]'), '');
    if (lower == 'lakilaki') return 'Laki-laki';
    if (lower == 'perempuan') return 'Perempuan';
    return '';
  }

  static String _normalizeDate(RegExpMatch match) {
    final day = match.group(1)!.padLeft(2, '0');
    final month = match.group(2)!.padLeft(2, '0');
    return '$day-$month-${match.group(3)}';
  }

}
