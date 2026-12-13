import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';

import 'package:tracking/core/notifications/smart_reminders.dart';
import 'package:tracking/features/program/data/jadwal_mingguan_store.dart';
import 'package:tracking/features/program/data/workout_widget_sync.dart';
import 'package:tracking/features/program/domain/catatan_gerakan.dart';
import 'package:tracking/features/program/domain/jadwal_mingguan.dart';
import 'package:tracking/features/program/domain/review_mingguan.dart';
import 'package:tracking/features/workout/data/models/exercise_entry.dart';
import 'package:tracking/features/workout/data/models/workout_session.dart';
import 'package:tracking/features/workout/domain/workout_export.dart';
import 'package:tracking/features/workout/presentation/workout_form_page.dart';

WorkoutSession _sesi(String id, DateTime tanggal, List<ExerciseEntry> gerakan) => WorkoutSession(
      id: id,
      userId: 'u',
      sessionDate: tanggal,
      createdAt: tanggal,
      exercises: gerakan,
    );

ExerciseEntry _beban(String nama, double kg, int reps) => ExerciseEntry(
      id: '$nama-$kg-$reps',
      sessionId: 's',
      userId: 'u',
      exerciseName: nama,
      weightKg: kg,
      sets: 3,
      reps: reps,
    );

void main() {
  final minggu = jadwalMinggu(ProgramJadwal.cowok, AlatJadwal.gym);

  group('pengingat jadwal workout', () {
    // Senin 14 Desember 2026, jam 08.00.
    final senin = DateTime(2026, 12, 14, 8);

    test('satu pengingat per hari yang ada latihannya, di jam yang dipilih', () {
      final hasil = jadwalWorkoutReminders(
        PengingatJadwalWorkout(menit: 18 * 60, minggu: minggu),
        senin,
      );
      final hariLatihan = minggu.where((h) => h.jenis != JenisHari.libur && h.gerakan.isNotEmpty).length;
      expect(hasil, hasLength(hariLatihan));
      expect(hasil.every((r) => r.waktu.hour == 18 && r.waktu.minute == 0), isTrue);
      expect(hasil.first.kind, ReminderKind.jadwalWorkout);
      expect(hasil.first.judul, contains(minggu.first.judul));
    });

    test('hari yang sudah tuntas dan jam yang lewat dilewati', () {
      final hasil = jadwalWorkoutReminders(
        PengingatJadwalWorkout(
          menit: 7 * 60,
          minggu: minggu,
          tanggalTuntas: {kunciTanggal(DateTime(2026, 12, 15))},
        ),
        senin,
      );
      final tanggal = hasil.map((r) => kunciTanggal(r.waktu)).toSet();
      expect(tanggal, isNot(contains('2026-12-14')));
      expect(tanggal, isNot(contains('2026-12-15')));
      expect(tanggal, contains('2026-12-16'));
    });

    test('tanpa jam pengingat tidak ada notifikasi', () {
      expect(jadwalWorkoutReminders(null, senin), isEmpty);
    });
  });

  group('catatan gerakan', () {
    test('rekor baru cuma kalau mengalahkan catatan sebelumnya', () {
      final sesi = [
        _sesi('a', DateTime(2026, 12, 1), [_beban('Bench Press', 40, 8)]),
        _sesi('b', DateTime(2026, 12, 8), [_beban('bench press', 42.5, 8)]),
      ];
      final c = catatanGerakan('Bench press', sesi)!;
      expect(c.terakhir.weightKg, 42.5);
      expect(c.rekor.weightKg, 42.5);
      expect(c.rekorBaru, isTrue);
    });

    test('catatan yang lebih ringan tidak menggeser rekor', () {
      final sesi = [
        _sesi('a', DateTime(2026, 12, 1), [_beban('Squat', 60, 5)]),
        _sesi('b', DateTime(2026, 12, 8), [_beban('Squat', 50, 8)]),
      ];
      final c = catatanGerakan('Squat', sesi)!;
      expect(c.terakhir.weightKg, 50);
      expect(c.rekor.weightKg, 60);
      expect(c.rekorBaru, isFalse);
    });

    test('catatan pertama belum dihitung rekor baru, gerakan asing null', () {
      final sesi = [
        _sesi('a', DateTime(2026, 12, 1), [_beban('Deadlift', 80, 5)]),
      ];
      expect(catatanGerakan('Deadlift', sesi)!.rekorBaru, isFalse);
      expect(catatanGerakan('Row', sesi), isNull);
    });

    test('takaran jadi jumlah set', () {
      expect(setDariTakaran('4 × 8-12'), 4);
      expect(setDariTakaran('3 x 45 detik'), 3);
      expect(setDariTakaran('20 menit'), isNull);
    });
  });

  group('isi awal form workout dari jadwal', () {
    test('encode lalu decode menghasilkan daftar yang sama', () {
      final daftar = [
        const PrefillLatihan(nama: 'Bench press', tipe: ExerciseType.beban, sets: 4),
        const PrefillLatihan(nama: 'Plank', tipe: ExerciseType.isometrik),
      ];
      final hasil = PrefillLatihan.decode(PrefillLatihan.encode(daftar));
      expect(hasil.map((p) => p.nama), ['Bench press', 'Plank']);
      expect(hasil.first.sets, 4);
      expect(hasil.last.tipe, ExerciseType.isometrik);
    });

    test('isi rusak atau kosong tidak bikin crash', () {
      expect(PrefillLatihan.decode(null), isEmpty);
      expect(PrefillLatihan.decode('bukan json'), isEmpty);
      expect(PrefillLatihan.decode('{"n":1}'), isEmpty);
    });
  });

  test('ringkasan review mingguan memuat jadwal, centang, dan angka gerakan', () {
    final hari = minggu.first;
    final gerakan = hari.gerakan.first;
    final senin = DateTime(2026, 12, 14);
    final teks = konteksReviewMingguan(
      program: ProgramJadwal.cowok,
      alat: AlatJadwal.gym,
      centang: {
        kunciTanggal(senin): {kunciGerakan(ProgramJadwal.cowok, AlatJadwal.gym, gerakan.nama)},
      },
      sesi: [
        _sesi('a', senin, [_beban(gerakan.nama, 40, 8)]),
      ],
      now: DateTime(2026, 12, 15, 9),
    );
    expect(teks, contains('1 dari ${hari.gerakan.length} gerakan dicentang'));
    expect(teks, contains(gerakan.nama));
    expect(teks, contains('40 kg'));
  });

  test('review mingguan tidak memuat gerakan yang terakhir dilakukan lebih dari 4 minggu lalu', () {
    final gerakan = minggu.first.gerakan;
    final teks = konteksReviewMingguan(
      program: ProgramJadwal.cowok,
      alat: AlatJadwal.gym,
      centang: const {},
      sesi: [
        _sesi('lama', DateTime(2026, 9, 1), [_beban(gerakan[0].nama, 30, 8)]),
        _sesi('baru', DateTime(2026, 12, 10), [_beban(gerakan[1].nama, 20, 10)]),
      ],
      now: DateTime(2026, 12, 15, 9),
    );
    expect(teks, isNot(contains('- ${gerakan[0].nama}:')));
    expect(teks, contains('- ${gerakan[1].nama}:'));
  });

  test('review mingguan: sesi tanpa angka tetap dihitung, sesi tanggal depan tidak', () {
    final gerakan = minggu.first.gerakan;
    final teks = konteksReviewMingguan(
      program: ProgramJadwal.cowok,
      alat: AlatJadwal.gym,
      centang: const {},
      sesi: [
        _sesi('lama', DateTime(2026, 9, 1), [_beban(gerakan[0].nama, 30, 8)]),
        _sesi('tanpa-angka', DateTime(2026, 12, 10), [
          ExerciseEntry(id: 'x', sessionId: 's', userId: 'u', exerciseName: gerakan[0].nama),
        ]),
        _sesi('lama2', DateTime(2026, 9, 1), [_beban(gerakan[1].nama, 20, 10)]),
        _sesi('depan', DateTime(2026, 12, 20), [_beban(gerakan[1].nama, 25, 10)]),
      ],
      now: DateTime(2026, 12, 15, 9),
    );
    expect(teks, contains('- ${gerakan[0].nama}:'));
    expect(teks, isNot(contains('- ${gerakan[1].nama}:')));
  });

  group('widget workout', () {
    test('tanpa program terpilih isinya kosong', () {
      expect(dataWidgetWorkout(pilihan: null, centang: const {}, now: DateTime(2026, 12, 14)), '{}');
    });

    test('jadwal tujuh hari dan nomor gerakan yang dicentang', () {
      const pilihan = PilihanJadwal(program: ProgramJadwal.cowok, alat: AlatJadwal.gym);
      final senin = minggu.first;
      final data = jsonDecode(dataWidgetWorkout(
        pilihan: pilihan,
        centang: {
          '2026-12-14': {kunciGerakan(ProgramJadwal.cowok, AlatJadwal.gym, senin.gerakan[1].nama)},
          '2026-12-01': {kunciGerakan(ProgramJadwal.cowok, AlatJadwal.gym, senin.gerakan[0].nama)},
        },
        now: DateTime(2026, 12, 14, 7),
      )) as Map<String, dynamic>;
      expect((data['hari'] as Map).length, 7);
      expect(data['hari']['1']['j'], senin.judul);
      expect(data['c'], {'2026-12-14': [1]});
    });
  });

  group('simpan jadwal ke catatan Workout', () {
    final hari = minggu.firstWhere((h) => h.jenis == JenisHari.latihan);
    final tanggal = DateTime(2026, 12, 14);

    test('hari dianggap sudah dicatat kalau ada gerakannya di tanggal itu', () {
      final nama = hari.gerakan.first.nama.toUpperCase();
      expect(hariSudahDicatat(hari, tanggal, [_sesi('a', tanggal, [_beban(nama, 40, 8)])]), isTrue);
    });

    test('sesi di tanggal lain atau berisi gerakan lain tidak dihitung', () {
      final sesi = [
        _sesi('a', DateTime(2026, 12, 13), [_beban(hari.gerakan.first.nama, 40, 8)]),
        _sesi('b', tanggal, [_beban('Gerakan lain', 20, 10)]),
      ];
      expect(hariSudahDicatat(hari, tanggal, sesi), isFalse);
    });

    test('simpan tanpa angka hanya membawa nama dan tipe', () {
      final entri = entriTanpaAngka(hari, AlatJadwal.gym);
      expect(entri.map((e) => e.exerciseName), [for (final g in hari.gerakan) g.nama]);
      for (final e in entri) {
        expect([e.weightKg, e.sets, e.reps, e.durationMinutes, e.durationSeconds], everyElement(isNull));
      }
      expect(barisLatihan(entri.first), contains('angka belum diisi'));
      // Entri kosong tidak boleh dianggap rekor.
      expect(
        catatanGerakan(hari.gerakan.first.nama, [_sesi('a', tanggal, entri)]),
        isNull,
      );
    });
  });
}
