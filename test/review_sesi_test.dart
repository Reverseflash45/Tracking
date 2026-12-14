import 'package:flutter_test/flutter_test.dart';

import 'package:tracking/features/workout/data/models/exercise_entry.dart';
import 'package:tracking/features/workout/data/models/workout_session.dart';
import 'package:tracking/features/workout/domain/review_sesi.dart';

WorkoutSession _sesi(String id, DateTime tanggal, List<ExerciseEntry> gerakan, {String? catatan}) =>
    WorkoutSession(id: id, userId: 'u', sessionDate: tanggal, createdAt: tanggal, notes: catatan, exercises: gerakan);

ExerciseEntry _beban(String nama, double? kg, int? reps) => ExerciseEntry(
  id: '$nama-$kg-$reps',
  sessionId: 's',
  userId: 'u',
  exerciseName: nama,
  weightKg: kg,
  sets: kg == null ? null : 3,
  reps: reps,
);

void main() {
  final lama = _sesi('a', DateTime(2026, 12, 1), [_beban('Bench Press', 40, 8)]);
  final tengah = _sesi('b', DateTime(2026, 12, 5), [_beban('Bench Press', 45, 6)]);
  final ini = _sesi('c', DateTime(2026, 12, 8), [
    _beban('Bench Press', 47.5, 6),
    _beban('Plank', null, null),
  ], catatan: 'Bahu agak pegal');
  final nanti = _sesi('d', DateTime(2026, 12, 12), [_beban('Bench Press', 60, 5)]);

  test('isi sesi, catatan, dan pembanding sebelum sesi ini ikut', () {
    final k = konteksReviewSesi(ini, [nanti, ini, tengah, lama]);
    expect(k, contains('Sesi latihan tanggal 2026-12-08'));
    expect(k, contains('Bench Press'));
    expect(k, contains('47,5'));
    expect(k, contains('Catatan sesi: Bahu agak pegal'));
    expect(k, contains('terakhir 45 kg'));
    expect(k, contains('(2026-12-05)'));
    expect(k, contains('Sesi ini memecahkan rekor itu.'));
  });

  test('sesi sesudahnya tidak ikut dibandingkan', () {
    final k = konteksReviewSesi(ini, [nanti, ini, tengah, lama]);
    expect(k, isNot(contains('60 kg')));
    expect(k, isNot(contains('2026-12-12')));
  });

  test('sesi pertama bilang belum ada pembanding', () {
    final k = konteksReviewSesi(lama, [lama, tengah, ini]);
    expect(k, contains('Belum ada catatan sebelum sesi ini'));
    expect(k, isNot(contains('memecahkan rekor')));
  });

  test('gerakan tanpa angka tetap tercantum', () {
    final k = konteksReviewSesi(ini, [ini]);
    expect(k, contains('Plank'));
    expect(k, contains('angka belum diisi'));
  });

  test('tidak pecah rekor kalau angkanya di bawah rekor', () {
    final turun = _sesi('e', DateTime(2026, 12, 9), [_beban('Bench Press', 42.5, 6)]);
    final k = konteksReviewSesi(turun, [lama, tengah, turun]);
    expect(k, contains('rekor 45 kg'));
    expect(k, isNot(contains('memecahkan rekor')));
  });
}
