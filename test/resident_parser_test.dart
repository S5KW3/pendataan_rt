import 'package:flutter_test/flutter_test.dart';
import 'package:pendataan_rt_flutter/models/resident.dart';
import 'package:pendataan_rt_flutter/services/resident_parser.dart';

void main() {
  group('ResidentParser', () {
    test('extracts a person when NIK, name and birth date are on one row', () {
      final people = ResidentParser.parse(
        'No NIK Nama Tempat/Tgl Lahir\n'
        '1 3174010201900001 BUDI SANTOSO JAKARTA, 02-01-1990 Laki-Laki',
      );

      expect(people, hasLength(1));
      expect(people.single.nik, '3174010201900001');
      expect(people.single.nama, 'BUDI SANTOSO');
      expect(people.single.tanggalLahir, '02-01-1990');
      expect(people.single.jenisKelamin, 'Laki-laki');
    });

    test('keeps all distinct 16-digit NIKs and does not duplicate repeats', () {
      final people = ResidentParser.parse(
        'NIK: 3174010201900001\nNama: BUDI SANTOSO\n'
        'NIK: 3174010302920002\nNama: SITI AMINAH\n'
        '3174010201900001',
      );

      expect(people.map((person) => person.nik).toSet(), {
        '3174010201900001',
        '3174010302920002',
      });
      expect(people, hasLength(2));
    });

    test('returns an empty list when there is no valid NIK', () {
      expect(ResidentParser.parse('Nama BUDI tanggal 02-01-1990'), isEmpty);
    });
  });
}
