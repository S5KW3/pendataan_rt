import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/resident.dart';

/// Penyimpanan lokal data warga di SQLite (hanya di perangkat).
///
/// Aturan:
/// - NIK unik. Saat scanning, NIK yang sudah tersimpan tidak ditambah lagi.
/// - Baris manual boleh tanpa NIK (tidak memakai unique constraint).
class DatabaseService {
  DatabaseService._();

  static final DatabaseService instance = DatabaseService._();

  Database? _db;

  Future<Database> get database async {
    final opened = _db;
    if (opened != null && opened.isOpen) return opened;

    final path = p.join(await getDatabasesPath(), 'pendataan_rt.db');
    final openedDb = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE residents (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            nik TEXT UNIQUE,
            nama TEXT NOT NULL,
            jenis_kelamin TEXT NOT NULL,
            tempat_lahir TEXT NOT NULL,
            tanggal_lahir TEXT NOT NULL,
            agama TEXT NOT NULL,
            status_perkawinan TEXT NOT NULL,
            pekerjaan TEXT NOT NULL,
            alamat TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
      },
    );
    _db = openedDb;
    return openedDb;
  }

  Future<List<Resident>> loadAll() async {
    final db = await database;
    final rows = await db.query('residents', orderBy: 'id ASC');
    return rows.map(_fromRow).toList();
  }

  /// Sisipkan data.
  /// Returns id baris baru, atau null bila NIK sudah ada di database.
  Future<int?> insertIfAbsent(Resident resident) async {
    final db = await database;
    final nik = resident.nik.trim();

    if (nik.isNotEmpty) {
      final existing = await db.query(
        'residents',
        columns: ['id'],
        where: 'nik = ?',
        whereArgs: [nik],
        limit: 1,
      );
      if (existing.isNotEmpty) return null;
    }

    final id = await db.insert('residents', _toMap(resident, createdAt: _nowIso()));
    return id > 0 ? id : null;
  }

  /// Perbarui data berdasarkan id. Kembali false bila NIK dipakai baris lain.
  Future<bool> updateResident(int id, Resident resident) async {
    final db = await database;
    final nik = resident.nik.trim();

    if (nik.isNotEmpty) {
      final clash = await db.query(
        'residents',
        columns: ['id'],
        where: 'nik = ? AND id != ?',
        whereArgs: [nik, id],
        limit: 1,
      );
      if (clash.isNotEmpty) return false;
    }

    await db.update('residents', _toMap(resident), where: 'id = ?', whereArgs: [id]);
    return true;
  }

  Future<void> deleteResident(int id) async {
    final db = await database;
    await db.delete('residents', where: 'id = ?', whereArgs: [id]);
  }

  Map<String, Object?> _toMap(Resident resident, {String? createdAt}) => <String, Object?>{
        'nik': resident.nik.trim().isEmpty ? null : resident.nik.trim(),
        'nama': resident.nama,
        'jenis_kelamin': resident.jenisKelamin,
        'tempat_lahir': resident.tempatLahir,
        'tanggal_lahir': resident.tanggalLahir,
        'agama': resident.agama,
        'status_perkawinan': resident.statusPerkawinan,
        'pekerjaan': resident.pekerjaan,
        'alamat': resident.alamat,
        if (createdAt != null) 'created_at': createdAt,
      };

  Resident _fromRow(Map<String, Object?> row) => Resident(
        id: row['id'] as int?,
        nama: (row['nama'] as String?) ?? '',
        nik: (row['nik'] as String?) ?? '',
        jenisKelamin: (row['jenis_kelamin'] as String?) ?? '',
        tempatLahir: (row['tempat_lahir'] as String?) ?? '',
        tanggalLahir: (row['tanggal_lahir'] as String?) ?? '',
        agama: (row['agama'] as String?) ?? '',
        statusPerkawinan: (row['status_perkawinan'] as String?) ?? '',
        pekerjaan: (row['pekerjaan'] as String?) ?? '',
        alamat: (row['alamat'] as String?) ?? '',
      );

  String _nowIso() => DateTime.now().toIso8601String();
}
