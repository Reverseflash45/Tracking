/// Rekor pribadi dan catatan terakhir untuk gerakan di jadwal mingguan.
///
/// Datanya dari sesi Workout biasa, bukan tabel baru. Gerakan di jadwal
/// dicocokkan dengan nama latihan di sesi (huruf besar kecil diabaikan), jadi
/// mencatat lewat tombol "Catat beban dan rep" di jadwal langsung mengisi ini.
library;

import '../../workout/data/models/exercise_entry.dart';
import '../../workout/data/models/workout_session.dart';
import '../../workout/domain/progressive_overload.dart';
import 'jadwal_mingguan.dart';

class CatatanGerakan {
  const CatatanGerakan({
    required this.terakhir,
    required this.tanggalTerakhir,
    required this.rekor,
    required this.tanggalRekor,
    required this.rekorBaru,
  });

  final ExerciseEntry terakhir;
  final DateTime tanggalTerakhir;

  /// Catatan terbaik sejauh ini. Bisa sama dengan [terakhir].
  final ExerciseEntry rekor;
  final DateTime tanggalRekor;

  /// Catatan terakhir memecahkan rekor sebelumnya. Catatan pertama kali
  /// tidak dihitung: belum ada yang dipecahkan.
  final bool rekorBaru;
}

/// Angka pembanding rekor: beban untuk latihan beban, rep untuk bodyweight,
/// lama tahanan untuk isometrik. Yang kedua dipakai kalau yang pertama seri,
/// mis. beban sama tapi repnya lebih banyak.
(double, double)? _skor(ExerciseEntry e) => switch (e.type) {
      ExerciseType.beban when e.weightKg != null && e.weightKg! > 0 =>
        (e.weightKg!, (e.reps ?? 0).toDouble()),
      ExerciseType.bodyweight when e.reps != null && e.reps! > 0 =>
        (e.progressionLevel.toDouble() * 1000 + e.reps!, e.weightKg ?? 0),
      ExerciseType.isometrik when e.durationSeconds != null && e.durationSeconds! > 0 =>
        (e.durationSeconds!.toDouble(), (e.sets ?? 0).toDouble()),
      _ => null,
    };

int _banding((double, double) a, (double, double) b) {
  final pertama = a.$1.compareTo(b.$1);
  return pertama != 0 ? pertama : a.$2.compareTo(b.$2);
}

/// Null kalau gerakan ini belum pernah dicatat dengan angka yang bisa
/// dibandingkan.
CatatanGerakan? catatanGerakan(String nama, List<WorkoutSession> sesi) {
  final target = nama.trim().toLowerCase();
  if (target.isEmpty) return null;

  // Urut dari yang paling lama supaya "memecahkan rekor" berarti lebih baik
  // dari semua yang sebelumnya. Sesi di hari yang sama diurutkan dari waktu
  // dibuatnya.
  final urut = [...sesi]..sort((a, b) {
      final t = a.sessionDate.compareTo(b.sessionDate);
      return t != 0 ? t : a.createdAt.compareTo(b.createdAt);
    });

  ExerciseEntry? terakhir;
  DateTime? tanggalTerakhir;
  ExerciseEntry? rekor;
  DateTime? tanggalRekor;
  (double, double)? skorRekor;
  var rekorBaru = false;

  for (final s in urut) {
    for (final e in s.exercises) {
      if (e.exerciseName.trim().toLowerCase() != target) continue;
      final skor = _skor(e);
      if (skor == null) continue;

      final adaSebelumnya = skorRekor != null;
      final lebihBaik = skorRekor == null || _banding(skor, skorRekor) > 0;
      if (lebihBaik) {
        rekor = e;
        tanggalRekor = s.sessionDate;
        skorRekor = skor;
      }
      terakhir = e;
      tanggalTerakhir = s.sessionDate;
      rekorBaru = adaSebelumnya && lebihBaik;
    }
  }

  if (terakhir == null) return null;
  return CatatanGerakan(
    terakhir: terakhir,
    tanggalTerakhir: tanggalTerakhir!,
    rekor: rekor!,
    tanggalRekor: tanggalRekor!,
    rekorBaru: rekorBaru,
  );
}

/// "40 kg × 3×8", "3×12", "3×12 +5 kg", "3×45 detik".
String labelCatatan(ExerciseEntry e) {
  final sets = e.sets;
  String kali(String isi) => sets != null && sets > 0 ? '$sets×$isi' : isi;
  return switch (e.type) {
    ExerciseType.beban => '${formatWeight(e.weightKg ?? 0)} kg × ${kali('${e.reps ?? '-'}')}',
    ExerciseType.bodyweight => e.weightKg != null && e.weightKg! > 0
        ? '${kali('${e.reps}')} +${formatWeight(e.weightKg!)} kg'
        : kali('${e.reps}'),
    ExerciseType.isometrik => kali('${e.durationSeconds} detik'),
    ExerciseType.cardio => '${e.durationMinutes ?? '-'} menit',
  };
}

/// Tipe latihan yang paling mungkin untuk satu gerakan di jadwal. Dipakai
/// saat mengisi form Workout dari jadwal; tetap bisa diganti di form.
ExerciseType tebakTipe(GerakanJadwal gerakan, AlatJadwal alat) {
  final takaran = gerakan.takaran.toLowerCase();
  if (takaran.contains('menit')) return ExerciseType.cardio;
  if (takaran.contains('detik')) return ExerciseType.isometrik;
  return alat == AlatJadwal.tanpaAlat ? ExerciseType.bodyweight : ExerciseType.beban;
}

/// Jumlah set dari takaran "4 × 8-12". Null kalau takarannya bukan set.
int? setDariTakaran(String takaran) {
  final cocok = RegExp(r'^\s*(\d+)\s*[×xX]').firstMatch(takaran);
  return cocok == null ? null : int.tryParse(cocok.group(1)!);
}

/// Tanggal itu sudah punya sesi Workout yang memuat salah satu gerakan dari
/// jadwal hari itu. Dipakai supaya tawaran menyimpan ke catatan tidak muncul
/// lagi untuk latihan yang sudah dicatat.
bool hariSudahDicatat(HariJadwal hari, DateTime tanggal, List<WorkoutSession> sesi) {
  final nama = {for (final g in hari.gerakan) g.nama.trim().toLowerCase()};
  return sesi.any(
    (s) =>
        s.sessionDate.year == tanggal.year &&
        s.sessionDate.month == tanggal.month &&
        s.sessionDate.day == tanggal.day &&
        s.exercises.any((e) => nama.contains(e.exerciseName.trim().toLowerCase())),
  );
}

/// Isi sesi kalau latihan jadwal disimpan tanpa angka: nama dan tipenya
/// saja. Beban, set, dan rep dibiarkan kosong, bukan dikarang dari takaran,
/// jadi rekor dan saran naik beban tidak ikut terpengaruh.
List<ExerciseEntry> entriTanpaAngka(HariJadwal hari, AlatJadwal alat) => [
      for (final g in hari.gerakan)
        ExerciseEntry(
          id: '',
          sessionId: '',
          userId: '',
          exerciseName: g.nama,
          type: tebakTipe(g, alat),
        ),
    ];
