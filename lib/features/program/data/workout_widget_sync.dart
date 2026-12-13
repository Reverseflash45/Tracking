import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../../core/domain/antrean_terbaru.dart';
import '../domain/jadwal_mingguan.dart';
import 'jadwal_mingguan_store.dart';

/// Kunci data widget. Harus sama dengan `KUNCI_DATA` di WorkoutWidget.kt.
const String kKunciWidgetWorkout = 'workout_widget';

const String _kWidgetAndroid = 'WorkoutWidget';

/// Data mentah untuk widget "Workout hari ini".
///
/// Isinya jadwal tujuh hari dan nomor gerakan yang sudah dicentang per
/// tanggal, mulai kemarin. Hari yang tampil dipilih widget sendiri dari
/// tanggal HP. Null pilihan berarti program belum dipilih, dan widget
/// menampilkan ajakan membuka Jadwal mingguan.
String dataWidgetWorkout({
  required PilihanJadwal? pilihan,
  required Map<String, Set<String>> centang,
  required DateTime now,
}) {
  if (pilihan == null) return jsonEncode({});
  final program = pilihan.program;
  final alat = pilihan.alat;
  final minggu = jadwalMinggu(program, alat);
  final kemarin = kunciTanggal(DateTime(now.year, now.month, now.day - 1));

  final selesai = <String, List<int>>{};
  for (final MapEntry(key: tanggal, value: kunci) in centang.entries) {
    if (tanggal.compareTo(kemarin) < 0 || kunci.isEmpty) continue;
    final hari = DateTime.tryParse(tanggal);
    if (hari == null) continue;
    final gerakan = minggu[hari.weekday - 1].gerakan;
    final nomor = [
      for (var i = 0; i < gerakan.length; i++)
        if (kunci.contains(kunciGerakan(program, alat, gerakan[i].nama))) i,
    ];
    if (nomor.isNotEmpty) selesai[tanggal] = nomor;
  }

  return jsonEncode({
    'hari': {
      for (final h in minggu)
        '${h.weekday}': {
          'j': h.judul,
          'g': [for (final g in h.gerakan) g.nama],
        },
    },
    'c': selesai,
  });
}

/// Mengirim ulang isi widget setiap kali pilihan atau centang berubah.
/// Hanya Android, sama seperti widget Rutinitas.
final workoutWidgetSyncProvider = Provider<void>((ref) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  final pilihan = ref.watch(pilihanJadwalProvider);
  final centang = ref.watch(centangJadwalProvider);
  // Selama masih dimuat jangan dikirim, supaya widget tidak sempat kosong.
  if (!pilihan.hasValue || !centang.hasValue) return;

  unawaited(_antreanWidget.tambah(dataWidgetWorkout(
    pilihan: pilihan.value,
    centang: centang.value ?? const {},
    now: DateTime.now(),
  )));
});

String? _terakhirDikirim;

// Kiriman diantrekan supaya kiriman lama tidak selesai belakangan dan
// mengembalikan progres yang sudah usang ke widget.
final _antreanWidget = AntreanTerbaru<String>(_kirim);

Future<void> _kirim(String data) async {
  if (data == _terakhirDikirim) return;
  try {
    await HomeWidget.saveWidgetData<String>(kKunciWidgetWorkout, data);
    await HomeWidget.updateWidget(androidName: _kWidgetAndroid);
    _terakhirDikirim = data;
  } catch (e) {
    debugPrint('Widget workout gagal diperbarui: $e');
  }
}
