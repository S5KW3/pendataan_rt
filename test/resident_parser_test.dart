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

    test('rejects a NIK that is part of a longer number', () {
      expect(ResidentParser.parse('31740102019000019 Laki-laki'), isEmpty);
      expect(ResidentParser.parse('x31740102019000019y'), isEmpty);
      expect(ResidentParser.parse('31740102019000012345'), isEmpty);
    });

    test('rejects a NIK with province code outside 11-94', () {
      expect(ResidentParser.parse('0174010201900001 BUDI SANTOSO'), isEmpty);
      expect(ResidentParser.parse('1074010201900001 BUDI SANTOSO'), isEmpty);
      expect(ResidentParser.parse('9974010201900001 BUDI SANTOSO'), isEmpty);
    });

    test('accepts province codes at the boundaries 11 and 94', () {
      expect(ResidentParser.parse('1100000000000000 BUDI'), hasLength(1));
      expect(ResidentParser.parse('9400000000000000 BUDI'), hasLength(1));
    });
  });
}
