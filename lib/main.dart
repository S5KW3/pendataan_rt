import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:printing/printing.dart';

import 'models/resident.dart';
import 'services/csv_service.dart';
import 'services/database_service.dart';
import 'services/resident_parser.dart';
import 'services/resident_pdf_service.dart';
import 'services/text_recognition_service.dart';

void main() => runApp(const PendataanRtApp());

class PendataanRtApp extends StatelessWidget {
  const PendataanRtApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Pendataan Warga RT',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B5B)),
          useMaterial3: true,
          textTheme: const TextTheme(
            bodyLarge: TextStyle(fontSize: 18),
            bodyMedium: TextStyle(fontSize: 17),
            titleLarge: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          inputDecorationTheme: const InputDecorationTheme(
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          ),
        ),
        home: const ResidentHomePage(),
      );
}

class ResidentHomePage extends StatefulWidget {
  const ResidentHomePage({super.key});

  @override
  State<ResidentHomePage> createState() => _ResidentHomePageState();
}

class _ResidentHomePageState extends State<ResidentHomePage> {
  final _db = DatabaseService.instance;
  final _recognition = TextRecognitionService();
  final _imagePicker = ImagePicker();
  final List<Resident> _residents = [];
  bool _loading = true;
  bool _busy = false;
  String _status = 'Data diproses lokal di perangkat ini.';

  @override
  void initState() {
    super.initState();
    _loadResidents();
  }

  @override
  void dispose() {
    _recognition.dispose();
    super.dispose();
  }

  Future<void> _loadResidents() async {
    try {
      final rows = await _db.loadAll();
      if (!mounted) return;
      setState(() {
        _residents
          ..clear()
          ..addAll(rows);
        _loading = false;
        _status = rows.isEmpty
            ? 'Belum ada data. Scan KK atau tambah anggota.'
            : '${rows.length} data dimuat dari penyimpanan lokal.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _notify('Gagal memuat data: $error');
    }
  }

  Future<void> _busyTask(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } catch (error) {
      _notify('Terjadi kendala: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _scanPhoto(ImageSource source) => _busyTask(() async {
        final photo = await _imagePicker.pickImage(source: source, imageQuality: 95);
        if (photo == null) return;
        final text = await _recognition.recognizeImage(photo.path);
        await _applyOcr(text);
      });

  Future<void> _scanPdf() => _busyTask(() async {
        final picked = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
          withData: true,
        );
        if (picked == null || picked.files.isEmpty) return;
        final file = picked.files.single;
        final Uint8List bytes = file.bytes ?? await File(file.path!).readAsBytes();
        final text = await _recognition.recognizePdf(bytes);
        await _applyOcr(text);
      });

  /// Menambahkan hasil scan ke database (append), bukan menimpa data lama.
  Future<void> _applyOcr(String text) async {
    final parsed = ResidentParser.parse(text);
    if (!mounted) return;

    if (parsed.isEmpty) {
      setState(() => _status = 'NIK 16 digit valid belum ditemukan. Coba foto lebih terang dan lurus.');
      _notify(_status);
      return;
    }

    final added = <Resident>[];
    var duplicates = 0;
    for (final person in parsed) {
      final id = await _db.insertIfAbsent(person);
      if (id == null) {
        duplicates++;
        continue;
      }
      added.add(person.copyWith(id: id));
    }

    if (!mounted) return;
    setState(() {
      _residents.addAll(added);
      _status = added.isEmpty
          ? 'Semua NIK dari hasil scan sudah ada di database.'
          : '${added.length} data ditambahkan'
              '${duplicates > 0 ? ', $duplicates sudah ada' : ''}';
    });
    _notify(_status);
  }

  Future<bool> _ensureDownloadPermission() async {
    if (!Platform.isAndroid) return true;
    final android = await DeviceInfoPlugin().androidInfo;
    if (android.version.sdkInt >= 29) return true;
    return (await Permission.storage.request()).isGranted;
  }

  Future<void> _exportCsv() => _busyTask(() async {
        if (_residents.isEmpty) {
          _notify('Belum ada data. Scan atau tambah data dulu.');
          return;
        }
        if (!await _ensureDownloadPermission()) {
          _notify('Izin penyimpanan diperlukan untuk Android versi lama.');
          return;
        }
        final uri = await FileSaver.instance.saveToDownloads(
          name: 'data_warga_${DateTime.now().millisecondsSinceEpoch}',
          bytes: CsvService.encode(_residents),
          fileExtension: 'csv',
          mimeType: MimeType.csv,
          subfolder: 'Pendataan RT',
        );
        _notify(uri == null ? 'Penyimpanan dibatalkan.' : 'CSV tersimpan di folder Download.');
      });

  Future<void> _exportPdfFromCsv() => _busyTask(() async {
        final picked = await FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['csv'],
          withData: true,
        );
        if (picked == null || picked.files.isEmpty) return;
        final file = picked.files.single;
        final bytes = file.bytes ?? await File(file.path!).readAsBytes();
        final pdfBytes = await ResidentPdfService.buildFromCsv(bytes);
        if (!await _ensureDownloadPermission()) {
          _notify('Izin penyimpanan diperlukan untuk Android versi lama.');
          return;
        }
        final uri = await FileSaver.instance.saveToDownloads(
          name: 'rekap_warga_${DateTime.now().millisecondsSinceEpoch}',
          bytes: pdfBytes,
          fileExtension: 'pdf',
          mimeType: MimeType.pdf,
          subfolder: 'Pendataan RT',
        );
        _notify(uri == null ? 'PDF tidak tersimpan.' : 'PDF dari CSV tersimpan di folder Download.');
      });

  Future<void> _printCurrentData() => _busyTask(() async {
        if (_residents.isEmpty) {
          _notify('Belum ada data untuk dicetak.');
          return;
        }
        final bytes = await ResidentPdfService.build(_residents);
        await Printing.layoutPdf(onLayout: (_) async => bytes);
      });

  Future<void> _addResident() async {
    final id = await _db.insertIfAbsent(const Resident());
    if (!mounted) return;
    if (id == null) {
      _notify('NIK ini sudah ada di database.');
      return;
    }
    setState(() => _residents.add(const Resident(id: id)));
  }

  void _updateResident(int index, Resident resident) {
    final previous = _residents[index];
    _residents[index] = resident.copyWith(id: previous.id);
    final id = previous.id;
    if (id != null) unawaited(_persistUpdate(id, resident));
  }

  Future<void> _persistUpdate(int id, Resident resident) async {
    try {
      final ok = await _db.updateResident(id, resident);
      if (!ok && mounted) {
        _notify('NIK sudah dipakai data lain; data dikembalikan.');
        await _loadResidents();
      }
    } catch (error) {
      if (mounted) _notify('Gagal menyimpan perubahan: $error');
    }
  }

  Future<void> _deleteResident(int index) async {
    final person = _residents[index];
    setState(() => _residents.removeAt(index));
    final id = person.id;
    if (id == null) return;
    try {
      await _db.deleteResident(id);
    } catch (error) {
      if (mounted) {
        _notify('Gagal menghapus data: $error');
        await _loadResidents();
      }
    }
  }

  void _notify(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message, style: const TextStyle(fontSize: 16))));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Pendataan Warga RT'),
          centerTitle: true,
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : SafeArea(
                child: Column(children: [
                  if (_busy) const LinearProgressIndicator(minHeight: 5),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              const Text('1. Scan KK', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              const Text('OCR berjalan offline. Untuk PDF, maksimal 10 halaman pertama diproses.'),
                              const SizedBox(height: 12),
                              _largeButton('Foto dengan Kamera', Icons.camera_alt, () => _scanPhoto(ImageSource.camera)),
                              const SizedBox(height: 10),
                              _largeButton('Pilih Gambar', Icons.image, () => _scanPhoto(ImageSource.gallery), outlined: true),
                              const SizedBox(height: 10),
                              _largeButton('Pilih PDF KK', Icons.picture_as_pdf, _scanPdf, outlined: true),
                            ]),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              Row(children: [
                                Expanded(child: Text('2. Periksa data (${_residents.length})',
                                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
                                IconButton.filledTonal(
                                  tooltip: 'Tambah anggota keluarga',
                                  onPressed: _busy ? null : _addResident,
                                  icon: const Icon(Icons.person_add_alt_1, size: 28),
                                ),
                              ]),
                              const SizedBox(height: 4),
                              const Text('Hasil OCR bisa salah. Pastikan NIK dan tanggal lahir benar sebelum ekspor.'),
                              const SizedBox(height: 12),
                              if (_residents.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 18),
                                  child: Text('Belum ada anggota. Scan KK atau tekan ikon tambah.', textAlign: TextAlign.center),
                                ),
                              ..._residents.asMap().entries.map((entry) => _residentEditor(entry.key, entry.value)),
                            ]),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                              const Text('3. Ekspor dan cetak', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 12),
                              _largeButton('Simpan CSV ke Download', Icons.table_view, _exportCsv),
                              const SizedBox(height: 10),
                              _largeButton('Pilih CSV → Buat PDF', Icons.upload_file, _exportPdfFromCsv, outlined: true),
                              const SizedBox(height: 10),
                              _largeButton('Cetak / Pratinjau dari Form', Icons.print, _printCurrentData, outlined: true),
                              const SizedBox(height: 8),
                              Text(_status, style: const TextStyle(fontSize: 15, color: Colors.black87)),
                            ]),
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Privasi: NIK adalah data pribadi. Simpan berkas dengan aman dan bagikan hanya bila berwenang. '
                          'PDF keluaran adalah rekap internal, bukan dokumen pemerintah.',
                          style: TextStyle(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ]),
              ),
      );

  Widget _residentEditor(int index, Resident person) => Card(
        key: ValueKey('resident-$index-${person.nik}-${person.nama}'),
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('Anggota ${index + 1}', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold))),
              IconButton(
                tooltip: 'Hapus anggota',
                onPressed: _busy ? null : () => _deleteResident(index),
                icon: const Icon(Icons.delete_outline, size: 28),
              ),
            ]),
            _field(index, 'Nama lengkap', person.nama, (v) => _residents[index].copyWith(nama: v)),
            _field(index, 'NIK (16 digit)', person.nik, (v) => _residents[index].copyWith(nik: v), keyboardType: TextInputType.number),
            _field(index, 'Jenis kelamin', person.jenisKelamin, (v) => _residents[index].copyWith(jenisKelamin: v)),
            _field(index, 'Tempat lahir', person.tempatLahir, (v) => _residents[index].copyWith(tempatLahir: v)),
            _field(index, 'Tanggal lahir (DD-MM-YYYY)', person.tanggalLahir, (v) => _residents[index].copyWith(tanggalLahir: v)),
            _field(index, 'Agama', person.agama, (v) => _residents[index].copyWith(agama: v)),
            _field(index, 'Status perkawinan', person.statusPerkawinan, (v) => _residents[index].copyWith(statusPerkawinan: v)),
            _field(index, 'Pekerjaan', person.pekerjaan, (v) => _residents[index].copyWith(pekerjaan: v)),
            _field(index, 'Alamat', person.alamat, (v) => _residents[index].copyWith(alamat: v)),
          ]),
        ),
      );

  Widget _field(int index, String label, String initial, Resident Function(String) update,
      {TextInputType keyboardType = TextInputType.text}) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextFormField(
          key: ValueKey('$index-$label'),
          initialValue: initial,
          keyboardType: keyboardType,
          style: const TextStyle(fontSize: 18),
          decoration: InputDecoration(labelText: label, labelStyle: const TextStyle(fontSize: 17)),
          onChanged: (value) {
            if (index >= 0 && index < _residents.length) {
              _updateResident(index, update(value));
            }
          },
        ),
      );

  Widget _largeButton(String label, IconData icon, VoidCallback onPressed, {bool outlined = false}) {
    final child = Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, size: 26),
      const SizedBox(width: 10),
      Flexible(child: Text(label, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
    ]);
    return SizedBox(
      height: 64,
      child: outlined
          ? OutlinedButton(onPressed: _busy ? null : onPressed, child: child)
          : FilledButton(onPressed: _busy ? null : onPressed, child: child),
    );
  }
}
