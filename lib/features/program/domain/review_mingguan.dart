/// Bahan untuk review mingguan AI dari Jadwal mingguan.
///
/// Yang dikirim cuma ringkasan: jadwal minggu ini, mana yang sudah dicentang,
/// dan gerakan di jadwal yang dilakukan 4 minggu terakhir. Rekor dan saran
/// naik beban gerakan itu tetap dihitung dari seluruh riwayat. Tidak ada
/// catatan bebas, berat badan, atau data dari fitur lain.
library;

import '../../workout/data/models/workout_session.dart';
import '../../workout/domain/progressive_overload.dart';
import 'catatan_gerakan.dart';
import 'jadwal_mingguan.dart';

const kPertanyaanReviewMingguan =
    'Review latihan saya minggu ini dari jadwal dan catatan di atas. Kasih '
    'tiga poin pendek: yang sudah bagus, yang perlu dibenahi, dan satu target '
    'konkret untuk minggu depan. Pakai angkanya kalau ada.';

const _namaHari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];

String konteksReviewMingguan({
  required ProgramJadwal program,
  required AlatJadwal alat,
  required Map<String, Set<String>> centang,
  required List<WorkoutSession> sesi,
  required DateTime now,
}) {
  final hariIni = DateTime(now.year, now.month, now.day);
  final senin = seninMingguIni(hariIni);
  final minggu = jadwalMinggu(program, alat);
  final b = StringBuffer()
    ..writeln('Program: ${program.label} (${program.keterangan}), alat: ${alat.label}.')
    ..writeln('Hari ini ${_namaHari[hariIni.weekday - 1]} ${kunciTanggal(hariIni)}.')
    ..writeln()
    ..writeln('Jadwal minggu ini dan centang selesai:');

  final namaGerakan = <String>{};
  for (final hari in minggu) {
    final tanggal = senin.add(Duration(days: hari.weekday - 1));
    final label = '${_namaHari[hari.weekday - 1]} (${hari.judul})';
    if (hari.gerakan.isEmpty) {
      b.writeln('- $label: libur');
      continue;
    }
    final selesai = jumlahSelesai(hari, program, alat, centang[kunciTanggal(tanggal)] ?? const {});
    final status = tanggal.isAfter(hariIni) ? 'belum sampai harinya' : '$selesai dari ${hari.gerakan.length} gerakan dicentang';
    b.writeln('- $label: $status');
    for (final g in hari.gerakan) {
      namaGerakan.add(g.nama);
    }
  }

  final batas = DateTime(hariIni.year, hariIni.month, hariIni.day - 28);
  final besok = DateTime(hariIni.year, hariIni.month, hariIni.day + 1);
  final terbaru = sesi
      .where((s) => !s.sessionDate.isBefore(batas) && s.sessionDate.isBefore(besok))
      .toList();
  bool baruDilakukan(String nama) {
    final target = nama.trim().toLowerCase();
    return terbaru.any(
      (s) => s.exercises.any((e) => e.exerciseName.trim().toLowerCase() == target),
    );
  }
  b
    ..writeln()
    ..writeln('Sesi Workout yang dicatat 4 minggu terakhir: ${terbaru.length}.');

  final baris = <String>[];
  for (final nama in namaGerakan) {
    // Hanya gerakan yang dilakukan 4 minggu terakhir, tapi rekor dan saran
    // tetap dihitung dari seluruh riwayat.
    if (!baruDilakukan(nama)) continue;
    final c = catatanGerakan(nama, sesi);
    if (c == null) continue;
    final saran = suggestOverload(nama, sesi);
    final bagian = [
      'terakhir ${labelCatatan(c.terakhir)} (${kunciTanggal(c.tanggalTerakhir)})',
      'rekor ${labelCatatan(c.rekor)}',
      if (c.rekorBaru) 'baru saja pecah rekor',
      if (saran != null) 'saran app: ${saran.targetLabel}',
    ];
    baris.add('- $nama: ${bagian.join(', ')}');
  }
  if (baris.isEmpty) {
    b.writeln('Belum ada beban atau rep yang dicatat untuk gerakan di jadwal.');
  } else {
    b.writeln('Angka per gerakan di jadwal:');
    baris.forEach(b.writeln);
  }
  return b.toString().trim();
}
