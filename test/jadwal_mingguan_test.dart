import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show User;
import 'package:tracking/core/supabase/supabase_client_provider.dart';
import 'package:tracking/features/program/data/jadwal_mingguan_store.dart';
import 'package:tracking/features/program/domain/jadwal_mingguan.dart';

/// Store yang menolak menulis, meniru SharedPreferences yang mengembalikan
/// false.
class _StoreMenolak extends JadwalMingguanStore {
  const _StoreMenolak();

  @override
  Future<void> simpanCentang(String userId, Map<String, Set<String>> centang) async =>
      throw const GagalMenyimpanJadwal();

  @override
  Future<void> simpanPilihan(String userId, PilihanJadwal pilihan) async =>
      throw const GagalMenyimpanJadwal();
}

const _user = User(
  id: 'u1',
  appMetadata: {},
  userMetadata: {},
  aud: 'authenticated',
  createdAt: '2026-01-01T00:00:00Z',
);

void main() {
  group('isi jadwal', () {
    test('tiap kombinasi program dan alat punya tujuh hari berurutan', () {
      for (final p in ProgramJadwal.values) {
        for (final a in AlatJadwal.values) {
          final minggu = jadwalMinggu(p, a);
          expect(minggu.map((h) => h.weekday), [1, 2, 3, 4, 5, 6, 7]);
        }
      }
    });

    test('urutan hari cowok', () {
      final minggu = jadwalMinggu(ProgramJadwal.cowok, AlatJadwal.gym);
      expect(minggu.map((h) => h.judul),
          ['Push', 'Pull', 'Legs', 'Rest aktif', 'Upper', 'Legs', 'Rest total']);
    });

    test('urutan hari cewek', () {
      final minggu = jadwalMinggu(ProgramJadwal.cewek, AlatJadwal.gym);
      expect(minggu.map((h) => h.judul),
          ['Lower A', 'Upper', 'Rest aktif', 'Lower B', 'Upper', 'Rest aktif', 'Rest total']);
    });

    test('Minggu selalu libur tanpa gerakan', () {
      for (final p in ProgramJadwal.values) {
        for (final a in AlatJadwal.values) {
          final minggu = jadwalMinggu(p, a).last;
          expect(minggu.jenis, JenisHari.libur);
          expect(minggu.gerakan, isEmpty);
        }
      }
    });

    test('hari latihan selalu punya gerakan dan tidak ada nama kembar', () {
      for (final p in ProgramJadwal.values) {
        for (final a in AlatJadwal.values) {
          for (final h in jadwalMinggu(p, a)) {
            if (h.jenis == JenisHari.libur) continue;
            expect(h.gerakan, isNotEmpty);
            final nama = h.gerakan.map((g) => g.nama).toList();
            expect(nama.toSet().length, nama.length, reason: '${p.key} ${a.key} ${h.judul}');
          }
        }
      }
    });

    test('Upper cowok diambil dari dua gerakan Push dan dua gerakan Pull', () {
      final minggu = jadwalMinggu(ProgramJadwal.cowok, AlatJadwal.dumbbell);
      final upper = minggu[4].gerakan.map((g) => g.nama).toList();
      expect(upper, [
        ...minggu[0].gerakan.take(2).map((g) => g.nama),
        ...minggu[1].gerakan.take(2).map((g) => g.nama),
      ]);
      expect(minggu[4].gerakan.every((g) => g.takaran == '3 × 8-12'), isTrue);
    });

    test('jadwalHari mengikuti DateTime.weekday', () {
      // 14 Desember 2026 jatuh di hari Senin.
      final senin = DateTime(2026, 12, 14);
      expect(jadwalHari(ProgramJadwal.cowok, AlatJadwal.tanpaAlat, senin).judul, 'Push');
      expect(
        jadwalHari(ProgramJadwal.cowok, AlatJadwal.tanpaAlat, senin.add(const Duration(days: 6)))
            .judul,
        'Rest total',
      );
    });
  });

  group('tanggal', () {
    test('seninMingguIni mundur ke Senin, jam dibuang', () {
      expect(seninMingguIni(DateTime(2026, 12, 13, 21, 30)), DateTime(2026, 12, 7));
      expect(seninMingguIni(DateTime(2026, 12, 14)), DateTime(2026, 12, 14));
    });

    test('kunciTanggal diberi nol di depan', () {
      expect(kunciTanggal(DateTime(2027, 1, 5)), '2027-01-05');
    });
  });

  group('centang', () {
    test('kunci gerakan membedakan alat', () {
      expect(
        kunciGerakan(ProgramJadwal.cowok, AlatJadwal.gym, 'Shoulder press'),
        isNot(kunciGerakan(ProgramJadwal.cowok, AlatJadwal.dumbbell, 'Shoulder press')),
      );
    });

    test('jumlahSelesai cuma menghitung gerakan hari itu', () {
      final h = jadwalMinggu(ProgramJadwal.cowok, AlatJadwal.tanpaAlat).first;
      final centang = {
        kunciGerakan(ProgramJadwal.cowok, AlatJadwal.tanpaAlat, 'Push up'),
        kunciGerakan(ProgramJadwal.cowok, AlatJadwal.tanpaAlat, 'Wall sit'),
        kunciGerakan(ProgramJadwal.cowok, AlatJadwal.gym, 'Pike push up'),
      };
      expect(jumlahSelesai(h, ProgramJadwal.cowok, AlatJadwal.tanpaAlat, centang), 1);
    });

    test('rapikanCentang membuang tanggal lama dan yang kosong', () {
      final hasil = rapikanCentang({
        '2026-01-01': {'a'},
        '2026-12-01': {'b'},
        '2026-12-10': <String>{},
      }, DateTime(2026, 12, 12));
      expect(hasil.keys, ['2026-12-01']);
    });
  });

  group('penyimpanan', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('pilihan dan centang bisa dibaca ulang', () async {
      const store = JadwalMingguanStore();
      expect(await store.bacaPilihan('u1'), isNull);

      await store.simpanPilihan(
        'u1',
        const PilihanJadwal(program: ProgramJadwal.cewek, alat: AlatJadwal.dumbbell),
      );
      final pilihan = await store.bacaPilihan('u1');
      expect(pilihan?.program, ProgramJadwal.cewek);
      expect(pilihan?.alat, AlatJadwal.dumbbell);

      await store.simpanCentang('u1', {
        '2026-12-12': {'x', 'y'},
      });
      expect(await store.bacaCentang('u1'), {
        '2026-12-12': {'x', 'y'},
      });

      // Akun lain di HP yang sama tidak ikut melihatnya.
      expect(await store.bacaPilihan('u2'), isNull);
      expect(await store.bacaCentang('u2'), isEmpty);
    });

    test('isi yang rusak dianggap kosong', () async {
      SharedPreferences.setMockInitialValues({
        'jadwal_mingguan_pilihan_u1': 'ngawur',
        'jadwal_mingguan_centang_u1': '{bukan json',
      });
      const store = JadwalMingguanStore();
      expect(await store.bacaPilihan('u1'), isNull);
      expect(await store.bacaCentang('u1'), isEmpty);
    });
  });

  group('controller', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    ProviderContainer wadah({JadwalMingguanStore store = const JadwalMingguanStore()}) {
      final c = ProviderContainer(overrides: [
        currentUserProvider.overrideWithValue(_user),
        jadwalMingguanStoreProvider.overrideWithValue(store),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    test('dua ganti beruntun tidak saling menimpa', () async {
      final c = wadah();
      final n = c.read(pilihanJadwalProvider.notifier);
      await n.pilih(const PilihanJadwal(program: ProgramJadwal.cowok, alat: AlatJadwal.tanpaAlat));

      await Future.wait([
        n.ganti(program: ProgramJadwal.cewek),
        n.ganti(alat: AlatJadwal.gym),
      ]);
      final hasil = c.read(pilihanJadwalProvider).value!;
      expect(hasil.program, ProgramJadwal.cewek);
      expect(hasil.alat, AlatJadwal.gym);
    });

    test('centang tidak berubah kalau gagal disimpan', () async {
      final c = wadah(store: const _StoreMenolak());
      await c.read(centangJadwalProvider.future);
      final n = c.read(centangJadwalProvider.notifier);

      await expectLater(
        n.ubah(DateTime(2026, 12, 12), 'x', true),
        throwsA(isA<GagalMenyimpanJadwal>()),
      );
      expect(c.read(centangJadwalProvider).value, isEmpty);
    });

    test('centang yang tersimpan sebelum dibaca tidak tertimpa', () async {
      final tanggal = DateTime.now();
      SharedPreferences.setMockInitialValues({
        'jadwal_mingguan_centang_u1': '{"${kunciTanggal(tanggal)}":["lama"]}',
      });
      final c = wadah();

      // Langsung mengubah tanpa menunggu bacaan pertama selesai.
      await c.read(centangJadwalProvider.notifier).ubah(tanggal, 'baru', true);
      expect(c.read(centangJadwalProvider).value?[kunciTanggal(tanggal)], {'lama', 'baru'});
    });
  });
}
