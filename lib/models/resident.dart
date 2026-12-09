class Resident {
  const Resident({
    this.id,
    this.nama = '',
    this.nik = '',
    this.jenisKelamin = '',
    this.tempatLahir = '',
    this.tanggalLahir = '',
    this.agama = '',
    this.statusPerkawinan = '',
    this.pekerjaan = '',
    this.alamat = '',
  });

  /// Id baris di SQLite; null bila data belum disimpan.
  final int? id;

  final String nama;
  final String nik;
  final String jenisKelamin;
  final String tempatLahir;
  final String tanggalLahir;
  final String agama;
  final String statusPerkawinan;
  final String pekerjaan;
  final String alamat;

  Resident copyWith({
    int? id,
    String? nama,
    String? nik,
    String? jenisKelamin,
    String? tempatLahir,
    String? tanggalLahir,
    String? agama,
    String? statusPerkawinan,
    String? pekerjaan,
    String? alamat,
  }) =>
      Resident(
        id: id ?? this.id,
        nama: nama ?? this.nama,
        nik: nik ?? this.nik,
        jenisKelamin: jenisKelamin ?? this.jenisKelamin,
        tempatLahir: tempatLahir ?? this.tempatLahir,
        tanggalLahir: tanggalLahir ?? this.tanggalLahir,
        agama: agama ?? this.agama,
        statusPerkawinan: statusPerkawinan ?? this.statusPerkawinan,
        pekerjaan: pekerjaan ?? this.pekerjaan,
        alamat: alamat ?? this.alamat,
      );

  List<String> toCsvRow() => [
        nama,
        nik,
        jenisKelamin,
        tempatLahir,
        tanggalLahir,
        agama,
        statusPerkawinan,
        pekerjaan,
        alamat,
      ];

  static const csvHeaders = <String>[
    'Nama',
    'NIK',
    'Jenis Kelamin',
    'Tempat Lahir',
    'Tanggal Lahir',
    'Agama',
    'Status Perkawinan',
    'Pekerjaan',
    'Alamat',
  ];

  factory Resident.fromCsvRow(List<dynamic> row) {
    String value(int index) => index < row.length ? row[index].toString().trim() : '';
    return Resident(
      nama: value(0),
      nik: value(1),
      jenisKelamin: value(2),
      tempatLahir: value(3),
      tanggalLahir: value(4),
      agama: value(5),
      statusPerkawinan: value(6),
      pekerjaan: value(7),
      alamat: value(8),
    );
  }
}
