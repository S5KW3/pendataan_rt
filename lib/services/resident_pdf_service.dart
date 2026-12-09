import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/resident.dart';
import 'csv_service.dart';

/// Membuat rekap internal, bukan replika/format dokumen resmi pemerintah.
class ResidentPdfService {
  ResidentPdfService._();

  static Future<Uint8List> build(List<Resident> residents, {String wilayah = 'RT ____ / RW ____'}) async {
    final document = pw.Document();
    final headers = ['No', 'Nama', 'NIK', 'JK', 'Tempat / Tgl Lahir', 'Agama', 'Status', 'Pekerjaan', 'Alamat'];
    final rows = residents.asMap().entries.map((entry) {
      final person = entry.value;
      final birth = [person.tempatLahir, person.tanggalLahir]
          .where((value) => value.trim().isNotEmpty)
          .join(', ');
      return <String>[
        '${entry.key + 1}', person.nama, person.nik, person.jenisKelamin,
        birth, person.agama, person.statusPerkawinan, person.pekerjaan, person.alamat,
      ];
    }).toList();

    document.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.fromLTRB(24, 24, 24, 38),
      footer: (context) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(width: 0.6))),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('Dicetak dari Aplikasi Pendataan RT • BUKAN DOKUMEN RESMI',
                style: const pw.TextStyle(fontSize: 8)),
            pw.Text('Halaman ${context.pageNumber} dari ${context.pagesCount}',
                style: const pw.TextStyle(fontSize: 8)),
          ],
        ),
      ),
      build: (context) => [
        pw.Center(
          child: pw.Column(children: [
            pw.Text('REKAP DATA WARGA', style: pw.TextStyle(fontSize: 17, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 3),
            pw.Text(wilayah, style: const pw.TextStyle(fontSize: 10)),
            pw.SizedBox(height: 3),
            pw.Text('SALINAN INTERNAL — TIDAK BERLAKU SEBAGAI KARTU KELUARGA',
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
          ]),
        ),
        pw.SizedBox(height: 12),
        // ignore: deprecated_member_use
        pw.Table.fromTextArray(
          headers: headers,
          data: rows,
          border: pw.TableBorder.all(color: PdfColors.grey700, width: 0.45),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
          headerStyle: pw.TextStyle(fontSize: 7, fontWeight: pw.FontWeight.bold),
          cellStyle: const pw.TextStyle(fontSize: 7),
          cellAlignment: pw.Alignment.centerLeft,
          headerAlignment: pw.Alignment.center,
          cellPadding: const pw.EdgeInsets.all(4),
          columnWidths: {
            0: const pw.FixedColumnWidth(22),
            1: const pw.FlexColumnWidth(1.5),
            2: const pw.FlexColumnWidth(1.4),
            3: const pw.FixedColumnWidth(44),
            4: const pw.FlexColumnWidth(1.4),
            5: const pw.FlexColumnWidth(0.7),
            6: const pw.FlexColumnWidth(1),
            7: const pw.FlexColumnWidth(1.1),
            8: const pw.FlexColumnWidth(1.5),
          },
        ),
        if (residents.isEmpty)
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 16),
            child: pw.Center(child: pw.Text('Belum ada data warga.')),
          ),
      ],
    ));
    return Uint8List.fromList(await document.save());
  }

  /// Jalur ekspor ulang langsung dari byte CSV yang dipilih pengguna.
  static Future<Uint8List> buildFromCsv(List<int> csvBytes, {String wilayah = 'RT ____ / RW ____'}) async {
    return build(CsvService.decode(csvBytes), wilayah: wilayah);
  }
}
