import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';

import '../models/resident.dart';

class CsvService {
  CsvService._();

  static Uint8List encode(List<Resident> residents) {
    final rows = <List<dynamic>>[
      Resident.csvHeaders,
      ...residents.map((resident) => resident.toCsvRow()),
    ];
    // BOM membantu Excel mengenali UTF-8; NIK selalu diperlakukan sebagai teks.
    return Uint8List.fromList(utf8.encode('\uFEFF${const ListToCsvConverter().convert(rows)}'));
  }

  static List<Resident> decode(List<int> bytes) {
    final content = utf8.decode(bytes, allowMalformed: true).replaceFirst('\uFEFF', '');
    final rows = const CsvToListConverter(shouldParseNumbers: false).convert(content);
    if (rows.isEmpty) return [];
    final first = rows.first.map((cell) => cell.toString().trim().toLowerCase()).toList();
    final hasHeader = first.contains('nik') || first.contains('nama');
    final dataRows = hasHeader ? rows.skip(1) : rows;
    return dataRows
        .where((row) => row.any((cell) => cell.toString().trim().isNotEmpty))
        .map((row) => Resident.fromCsvRow(row))
        .toList();
  }
}
