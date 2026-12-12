/// Jadwal latihan mingguan dengan hari yang tetap.
///
/// Beda dengan Program naik berat yang bergantian A dan B tiga kali seminggu,
/// di sini tiap hari sudah punya isinya sendiri: Senin selalu Push, Minggu
/// selalu libur. Jadi tidak perlu ingat kemarin sesi apa, cukup buka dan lihat
/// hari ini latihan apa.
///
/// Sama seperti program naik berat, isinya `const` Dart dan ikut ke dalam APK.
/// Daftar gerakannya sama untuk semua orang dan tidak pernah berubah per akun.
library;

enum ProgramJadwal {
  cowok('cowok', 'Cowok', 'Push, pull, legs'),
  cewek('cewek', 'Cewek', 'Fokus bokong dan kaki');

  const ProgramJadwal(this.key, this.label, this.keterangan);

  final String key;
  final String label;
  final String keterangan;

  static ProgramJadwal? fromKey(String? value) {
    for (final p in values) {
      if (p.key == value) return p;
    }
    return null;
  }
}

enum AlatJadwal {
  tanpaAlat('tanpa_alat', 'Tanpa alat', 'Cukup lantai, tembok, dan handuk'),
  dumbbell('dumbbell', 'Dumbbell', 'Sepasang dumbbell dan satu resistance band'),
  gym('gym', 'Gym', 'Barbell, cable, dan mesin');

  const AlatJadwal(this.key, this.label, this.keterangan);

  final String key;
  final String label;
  final String keterangan;

  static AlatJadwal? fromKey(String? value) {
    for (final a in values) {
      if (a.key == value) return a;
    }
    return null;
  }
}

enum JenisHari { latihan, restAktif, libur }

class GerakanJadwal {
  const GerakanJadwal(this.nama, this.takaran);

  final String nama;

  /// "4 × 8-12", "3 × 10 / kaki", "2 × 45 detik".
  final String takaran;
}

class HariJadwal {
  const HariJadwal({
    required this.weekday,
    required this.judul,
    required this.jenis,
    required this.gerakan,
  });

  /// 1 = Senin sampai 7 = Minggu, sama dengan DateTime.weekday.
  final int weekday;
  final String judul;
  final JenisHari jenis;
  final List<GerakanJadwal> gerakan;

  String get namaHari => kNamaHari[weekday - 1];
  String get namaHariPendek => kNamaHari[weekday - 1].substring(0, 3);
}

const kNamaHari = [
  'Senin',
  'Selasa',
  'Rabu',
  'Kamis',
  'Jumat',
  'Sabtu',
  'Minggu',
];

// Hari rest aktif isinya sama untuk semua program dan semua alat: jalan santai
// supaya badan tetap gerak, plus core yang tidak membebani otot yang sedang
// pulih.
const _restAktif = [
  GerakanJadwal('Jalan santai', '20-30 menit'),
  GerakanJadwal('Plank', '3 × 45 detik'),
  GerakanJadwal('Leg raise', '3 × 12'),
  GerakanJadwal('Dead bug', '3 × 10 / sisi'),
];

class _BlokCowok {
  const _BlokCowok({required this.push, required this.pull, required this.legs});

  final List<GerakanJadwal> push;
  final List<GerakanJadwal> pull;
  final List<GerakanJadwal> legs;

  /// Hari Jumat: dua gerakan pertama dari Push dan dua dari Pull. Repnya
  /// disamakan 3 × 8-12 karena volumenya dibagi dua kelompok otot.
  List<GerakanJadwal> get upper => [
        for (final g in [...push.take(2), ...pull.take(2)])
          GerakanJadwal(g.nama, '3 × 8-12'),
      ];
}

class _BlokCewek {
  const _BlokCewek({required this.lowerA, required this.upper, required this.lowerB});

  final List<GerakanJadwal> lowerA;
  final List<GerakanJadwal> upper;
  final List<GerakanJadwal> lowerB;
}

const _cowok = {
  AlatJadwal.tanpaAlat: _BlokCowok(
    push: [
      GerakanJadwal('Push up', '4 × 8-15'),
      GerakanJadwal('Pike push up', '3 × 6-12'),
      GerakanJadwal('Decline push up', '3 × 8-12'),
      GerakanJadwal('Diamond push up', '3 × 6-12'),
    ],
    pull: [
      GerakanJadwal('Towel row di pintu', '4 × 8-12'),
      GerakanJadwal('Prone Y-T-W', '3 × 10'),
      GerakanJadwal('Superman hold', '3 × 30 detik'),
      GerakanJadwal('Reverse snow angel', '3 × 12'),
    ],
    legs: [
      GerakanJadwal('Squat tempo 3 detik', '4 × 15-20'),
      GerakanJadwal('Bulgarian split squat', '3 × 8-12 / kaki'),
      GerakanJadwal('Single leg glute bridge', '3 × 10-15 / kaki'),
      GerakanJadwal('Calf raise satu kaki', '3 × 15'),
      GerakanJadwal('Wall sit', '2 × 45 detik'),
    ],
  ),
  AlatJadwal.dumbbell: _BlokCowok(
    push: [
      GerakanJadwal('Dumbbell floor press', '4 × 8-12'),
      GerakanJadwal('Shoulder press', '3 × 8-12'),
      GerakanJadwal('Lateral raise', '3 × 12-15'),
      GerakanJadwal('Floor fly', '3 × 10-12'),
      GerakanJadwal('Overhead triceps extension', '3 × 10-12'),
    ],
    pull: [
      GerakanJadwal('One arm dumbbell row', '4 × 8-12 / tangan'),
      GerakanJadwal('Band lat pulldown', '3 × 12-15'),
      GerakanJadwal('Band pull apart', '3 × 15'),
      GerakanJadwal('Bicep curl', '3 × 10-12'),
      GerakanJadwal('Hammer curl', '2 × 10-12'),
    ],
    legs: [
      GerakanJadwal('Goblet squat', '4 × 8-12'),
      GerakanJadwal('Dumbbell Romanian deadlift', '3 × 8-12'),
      GerakanJadwal('Bulgarian split squat', '3 × 8-10 / kaki'),
      GerakanJadwal('Glute bridge dumbbell', '3 × 12'),
      GerakanJadwal('Calf raise', '3 × 15'),
    ],
  ),
  AlatJadwal.gym: _BlokCowok(
    push: [
      GerakanJadwal('Bench press', '4 × 6-10'),
      GerakanJadwal('Incline dumbbell press', '3 × 8-12'),
      GerakanJadwal('Shoulder press', '3 × 8-10'),
      GerakanJadwal('Cable lateral raise', '3 × 12-15'),
      GerakanJadwal('Triceps pushdown', '3 × 10-12'),
    ],
    pull: [
      GerakanJadwal('Pull up / lat pulldown', '4 × 6-10'),
      GerakanJadwal('Seated cable row', '3 × 8-12'),
      GerakanJadwal('Face pull', '3 × 12-15'),
      GerakanJadwal('Barbell curl', '3 × 8-12'),
      GerakanJadwal('Hammer curl', '2 × 10-12'),
    ],
    legs: [
      GerakanJadwal('Back squat', '4 × 6-10'),
      GerakanJadwal('Romanian deadlift', '3 × 8-10'),
      GerakanJadwal('Leg press', '3 × 10-12'),
      GerakanJadwal('Leg curl', '3 × 10-12'),
      GerakanJadwal('Calf raise mesin', '3 × 12-15'),
    ],
  ),
};

const _cewek = {
  AlatJadwal.tanpaAlat: _BlokCewek(
    lowerA: [
      GerakanJadwal('Squat tempo 3 detik', '4 × 15-20'),
      GerakanJadwal('Reverse lunge', '3 × 10-12 / kaki'),
      GerakanJadwal('Glute bridge', '3 × 15-20'),
      GerakanJadwal('Side lying leg raise', '3 × 15 / sisi'),
      GerakanJadwal('Calf raise satu kaki', '3 × 15'),
    ],
    upper: [
      GerakanJadwal('Knee push up', '3 × 8-15'),
      GerakanJadwal('Pike push up', '3 × 6-10'),
      GerakanJadwal('Towel row di pintu', '3 × 8-12'),
      GerakanJadwal('Prone Y-T-W', '3 × 10'),
      GerakanJadwal('Plank shoulder tap', '3 × 10 / sisi'),
    ],
    lowerB: [
      GerakanJadwal('Single leg glute bridge', '3 × 10-15 / kaki'),
      GerakanJadwal('Bulgarian split squat', '3 × 8-12 / kaki'),
      GerakanJadwal('Donkey kick', '3 × 15 / kaki'),
      GerakanJadwal('Fire hydrant', '3 × 15 / kaki'),
      GerakanJadwal('Wall sit', '2 × 45 detik'),
    ],
  ),
  AlatJadwal.dumbbell: _BlokCewek(
    lowerA: [
      GerakanJadwal('Goblet squat', '4 × 10-12'),
      GerakanJadwal('Dumbbell reverse lunge', '3 × 10 / kaki'),
      GerakanJadwal('Glute bridge dumbbell', '3 × 12-15'),
      GerakanJadwal('Sumo squat dumbbell', '3 × 12'),
      GerakanJadwal('Calf raise', '3 × 15'),
    ],
    upper: [
      GerakanJadwal('Dumbbell floor press', '3 × 10-12'),
      GerakanJadwal('Shoulder press', '3 × 10-12'),
      GerakanJadwal('One arm dumbbell row', '3 × 10-12 / tangan'),
      GerakanJadwal('Lateral raise', '3 × 12-15'),
      GerakanJadwal('Band pull apart', '3 × 15'),
    ],
    lowerB: [
      GerakanJadwal('Dumbbell Romanian deadlift', '4 × 10-12'),
      GerakanJadwal('Bulgarian split squat', '3 × 8-10 / kaki'),
      GerakanJadwal('Single leg glute bridge', '3 × 12 / kaki'),
      GerakanJadwal('Band lateral walk', '3 × 12 langkah / sisi'),
      GerakanJadwal('Donkey kick', '3 × 15 / kaki'),
    ],
  ),
  AlatJadwal.gym: _BlokCewek(
    lowerA: [
      GerakanJadwal('Hip thrust', '4 × 8-12'),
      GerakanJadwal('Back squat', '3 × 8-10'),
      GerakanJadwal('Leg press', '3 × 10-12'),
      GerakanJadwal('Cable kickback', '3 × 12-15 / kaki'),
      GerakanJadwal('Hip abduction mesin', '3 × 15'),
    ],
    upper: [
      GerakanJadwal('Pull up / lat pulldown', '3 × 10-12'),
      GerakanJadwal('Seated cable row', '3 × 10-12'),
      GerakanJadwal('Shoulder press', '3 × 10-12'),
      GerakanJadwal('Incline dumbbell press', '3 × 10-12'),
      GerakanJadwal('Cable lateral raise', '3 × 12-15'),
    ],
    lowerB: [
      GerakanJadwal('Romanian deadlift', '4 × 8-10'),
      GerakanJadwal('Bulgarian split squat', '3 × 8-10 / kaki'),
      GerakanJadwal('Leg curl', '3 × 10-12'),
      GerakanJadwal('Cable kickback', '3 × 12-15 / kaki'),
      GerakanJadwal('Hip abduction mesin', '3 × 15'),
    ],
  ),
};

HariJadwal _latihan(int weekday, String judul, List<GerakanJadwal> gerakan) =>
    HariJadwal(weekday: weekday, judul: judul, jenis: JenisHari.latihan, gerakan: gerakan);

HariJadwal _restAktifHari(int weekday) => HariJadwal(
      weekday: weekday,
      judul: 'Rest aktif',
      jenis: JenisHari.restAktif,
      gerakan: _restAktif,
    );

HariJadwal _libur(int weekday) => HariJadwal(
      weekday: weekday,
      judul: 'Rest total',
      jenis: JenisHari.libur,
      gerakan: const [],
    );

/// Tujuh hari, Senin sampai Minggu.
List<HariJadwal> jadwalMinggu(ProgramJadwal program, AlatJadwal alat) {
  switch (program) {
    case ProgramJadwal.cowok:
      final b = _cowok[alat]!;
      return [
        _latihan(1, 'Push', b.push),
        _latihan(2, 'Pull', b.pull),
        _latihan(3, 'Legs', b.legs),
        _restAktifHari(4),
        _latihan(5, 'Upper', b.upper),
        _latihan(6, 'Legs', b.legs),
        _libur(7),
      ];
    case ProgramJadwal.cewek:
      final b = _cewek[alat]!;
      return [
        _latihan(1, 'Lower A', b.lowerA),
        _latihan(2, 'Upper', b.upper),
        _restAktifHari(3),
        _latihan(4, 'Lower B', b.lowerB),
        _latihan(5, 'Upper', b.upper),
        _restAktifHari(6),
        _libur(7),
      ];
  }
}

HariJadwal jadwalHari(ProgramJadwal program, AlatJadwal alat, DateTime tanggal) =>
    jadwalMinggu(program, alat)[tanggal.weekday - 1];

/// Kunci centang satu gerakan.
///
/// Program dan alat ikut di dalam kunci. Kalau minggu ini kamu pindah dari
/// tanpa alat ke gym, centang "Push up" yang kemarin tidak ikut terbawa ke
/// "Bench press", karena memang bukan latihan yang sama.
String kunciGerakan(ProgramJadwal program, AlatJadwal alat, String nama) =>
    '${program.key}:${alat.key}:$nama';

/// "2026-12-12", dipakai sebagai kunci tanggal di penyimpanan.
String kunciTanggal(DateTime tanggal) {
  String dua(int n) => n.toString().padLeft(2, '0');
  return '${tanggal.year}-${dua(tanggal.month)}-${dua(tanggal.day)}';
}

/// Senin di minggu yang sama dengan [tanggal], jam 00:00.
DateTime seninMingguIni(DateTime tanggal) {
  final hari = DateTime(tanggal.year, tanggal.month, tanggal.day);
  return hari.subtract(Duration(days: hari.weekday - 1));
}

/// Berapa gerakan [hari] yang sudah dicentang dari [centang].
int jumlahSelesai(
  HariJadwal hari,
  ProgramJadwal program,
  AlatJadwal alat,
  Set<String> centang,
) =>
    hari.gerakan.where((g) => centang.contains(kunciGerakan(program, alat, g.nama))).length;
