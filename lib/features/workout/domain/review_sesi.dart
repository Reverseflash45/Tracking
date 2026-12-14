/// Bahan untuk review AI satu sesi di Riwayat.
///
/// Yang dikirim: tanggal sesi, isi latihannya, catatan sesi kalau ada, dan
/// untuk tiap gerakan, catatan terakhir serta rekor sebelum sesi ini. Sesi
/// yang lebih baru dari sesi ini tidak ikut, supaya reviewnya tentang hari
/// itu, bukan tentang keadaan sekarang.
library;

import '../../program/domain/catatan_gerakan.dart';
import '../data/models/workout_session.dart';
import 'workout_export.dart';

const kPertanyaanReviewSesi =
    'Review sesi latihan saya di atas. Kasih tiga poin pendek: yang sudah '
    'bagus, yang perlu dibenahi, dan target konkret untuk sesi berikutnya '
    'dengan gerakan yang sama. Bandingkan dengan sesi sebelumnya kalau ada '
    'angkanya.';

String _tanggal(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Sesi [a] terjadi sebelum [b]: tanggalnya lebih awal, atau di hari yang sama
/// tapi dibuat lebih dulu.
bool _lebihAwal(WorkoutSession a, WorkoutSession b) {
  final t = a.sessionDate.compareTo(b.sessionDate);
  return t != 0 ? t < 0 : a.createdAt.isBefore(b.createdAt);
}

String konteksReviewSesi(WorkoutSession sesi, List<WorkoutSession> semua) {
  final sebelumnya = [
    for (final s in semua)
      if (s.id != sesi.id && _lebihAwal(s, sesi)) s,
  ];

  final b = StringBuffer()
    ..writeln('Sesi latihan tanggal ${_tanggal(sesi.sessionDate)}.')
    ..writeln('Isi sesi:');
  for (final e in sesi.exercises) {
    b.writeln('- ${barisLatihan(e)}');
  }
  final catatan = sesi.notes?.trim();
  if (catatan != null && catatan.isNotEmpty) b.writeln('Catatan sesi: $catatan');

  final pembanding = <String>[];
  final sudah = <String>{};
  for (final e in sesi.exercises) {
    final nama = e.exerciseName.trim();
    if (!sudah.add(nama.toLowerCase())) continue;
    final c = catatanGerakan(nama, sebelumnya);
    if (c == null) continue;
    // Dihitung ulang bersama sesi ini untuk tahu apakah sesi ini pecah rekor.
    final sesudah = catatanGerakan(nama, [...sebelumnya, sesi]);
    final pecah = sesudah != null && sesudah.rekorBaru && sesi.exercises.contains(sesudah.terakhir);
    pembanding.add(
      '- $nama: terakhir ${labelCatatan(c.terakhir)} (${_tanggal(c.tanggalTerakhir)}), '
      'rekor ${labelCatatan(c.rekor)} (${_tanggal(c.tanggalRekor)})'
      '${pecah ? '. Sesi ini memecahkan rekor itu.' : ''}',
    );
  }
  b.writeln();
  if (pembanding.isEmpty) {
    b.writeln('Belum ada catatan sebelum sesi ini untuk gerakan yang sama.');
  } else {
    b.writeln('Sebelum sesi ini:');
    pembanding.forEach(b.writeln);
  }
  return b.toString().trim();
}
