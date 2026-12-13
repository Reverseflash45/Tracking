import 'dart:async';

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

/// Mencatat urutan tulisan ke HP.
class _StorePencatat extends JadwalMingguanStore {
  _StorePencatat();

  final urutan = <String>[];

  @override
  Future<void> simpanKotor(String userId, Set<String> tanggal) async {
    urutan.add('kotor');
    await super.simpanKotor(userId, tanggal);
  }

  @override
  Future<void> simpanCentang(String userId, Map<String, Set<String>> centang) async {
    urutan.add('centang');
    await super.simpanCentang(userId, centang);
  }
}

/// Server tiruan di memori. [mati] meniru tanpa sinyal atau tabel yang
/// belum dibuat.
class _RemotePalsu implements JadwalMingguanRemote {
  bool mati = false;
  PilihanJadwal? pilihan;
  final centang = <String, Set<String>>{};
  final dikirim = <String>[];

  void _cek() {
    if (mati) throw Exception('tanpa sinyal');
  }

  @override
  Future<PilihanJadwal?> ambilPilihan(String userId) async {
    _cek();
    return pilihan;
  }

  @override
  Future<void> simpanPilihan(String userId, PilihanJadwal p) async {
    _cek();
    pilihan = p;
  }

  @override
  Future<Map<String, Set<String>>> ambilCentang(String userId, String sejak) async {
    _cek();
    return {
      for (final e in centang.entries)
        if (e.key.compareTo(sejak) >= 0) e.key: {...e.value},
    };
  }

  @override
  Future<void> gantiCentang(String userId, String tanggal, Set<String> kunci) async {
    _cek();
    dikirim.add(tanggal);
    if (kunci.isEmpty) {
      centang.remove(tanggal);
    } else {
      centang[tanggal] = {...kunci};
    }
  }
}

/// Kiriman centang pertama tertahan sampai [lepas] dipanggil, untuk meniru
/// sinyal lambat saat pengguna masih mencentang.
class _RemoteLambat extends _RemotePalsu {
  final _pintu = Completer<void>();
  var _pertama = true;

  void lepas() => _pintu.complete();

  @override
  Future<void> gantiCentang(String userId, String tanggal, Set<String> kunci) async {
    if (_pertama) {
      _pertama = false;
      await _pintu.future;
    }
    return super.gantiCentang(userId, tanggal, kunci);
  }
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

    ProviderContainer wadah({
      JadwalMingguanStore store = const JadwalMingguanStore(),
      _RemotePalsu? remote,
    }) {
      final c = ProviderContainer(overrides: [
        currentUserProvider.overrideWithValue(_user),
        jadwalMingguanStoreProvider.overrideWithValue(store),
        jadwalMingguanRemoteProvider.overrideWithValue(remote ?? _RemotePalsu()),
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

    test('tanggal ditandai belum terkirim sebelum centangnya disimpan', () async {
      final store = _StorePencatat();
      final c = wadah(store: store);
      await c.read(centangJadwalProvider.future);

      await c.read(centangJadwalProvider.notifier).ubah(DateTime(2026, 12, 12), 'x', true);
      expect(store.urutan.take(2), ['kotor', 'centang']);
    });

    test('tanda belum terkirim dikembalikan kalau centang gagal disimpan', () async {
      SharedPreferences.setMockInitialValues({
        'jadwal_mingguan_kotor_u1': ['2026-12-10'],
      });
      final c = wadah(store: const _StoreMenolak());
      await c.read(centangJadwalProvider.future);

      await expectLater(
        c.read(centangJadwalProvider.notifier).ubah(DateTime(2026, 12, 12), 'x', true),
        throwsA(isA<GagalMenyimpanJadwal>()),
      );
      expect(await const JadwalMingguanStore().bacaKotor('u1'), {'2026-12-10'});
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

    /// Tunggu antrean sinkron di belakang layar selesai.
    Future<void> tunggu() async {
      for (var i = 0; i < 20; i++) {
        await Future<void>.delayed(Duration.zero);
      }
    }

    test('centang dari versi lama ikut naik ke server sekali', () async {
      final hariIni = kunciTanggal(DateTime.now());
      SharedPreferences.setMockInitialValues({
        'jadwal_mingguan_centang_u1': '{"$hariIni":["a","b"]}',
        'jadwal_mingguan_pilihan_u1': 'cowok|gym',
      });
      final remote = _RemotePalsu();
      final c = wadah(remote: remote);
      await c.read(centangJadwalProvider.future);
      await c.read(pilihanJadwalProvider.future);
      await tunggu();

      expect(remote.centang[hariIni], {'a', 'b'});
      expect(remote.pilihan?.alat, AlatJadwal.gym);
      expect(c.read(centangJadwalProvider).value?[hariIni], {'a', 'b'});
    });

    test('centang dari HP lain ikut muncul', () async {
      final hariIni = kunciTanggal(DateTime.now());
      SharedPreferences.setMockInitialValues({'jadwal_mingguan_tersinkron_u1': true});
      final remote = _RemotePalsu()..centang[hariIni] = {'dari-hp-lain'};
      final c = wadah(remote: remote);
      await c.read(centangJadwalProvider.future);
      await tunggu();

      expect(c.read(centangJadwalProvider).value?[hariIni], {'dari-hp-lain'});
    });

    test('tanpa sinyal: centang tetap tersimpan dan dikirim nanti', () async {
      final tanggal = DateTime.now();
      final remote = _RemotePalsu()..mati = true;
      final c = wadah(remote: remote);
      await c.read(centangJadwalProvider.future);
      await c.read(centangJadwalProvider.notifier).ubah(tanggal, 'x', true);
      await tunggu();

      expect(c.read(centangJadwalProvider).value?[kunciTanggal(tanggal)], {'x'});
      expect(remote.centang, isEmpty);
      expect(await const JadwalMingguanStore().bacaKotor('u1'), {kunciTanggal(tanggal)});

      // Sinyal kembali: app dibuka lagi.
      remote.mati = false;
      final c2 = wadah(remote: remote);
      await c2.read(centangJadwalProvider.future);
      await tunggu();
      expect(remote.centang[kunciTanggal(tanggal)], {'x'});
      expect(await const JadwalMingguanStore().bacaKotor('u1'), isEmpty);
    });

    test('pilihan lama tetap naik walau centang sudah pernah sinkron', () async {
      SharedPreferences.setMockInitialValues({
        'jadwal_mingguan_tersinkron_u1': true,
        'jadwal_mingguan_pilihan_u1': 'cowok|gym',
      });
      final remote = _RemotePalsu();
      final c = wadah(remote: remote);
      await c.read(pilihanJadwalProvider.future);
      await tunggu();

      expect(remote.pilihan?.alat, AlatJadwal.gym);
      expect(c.read(pilihanJadwalProvider).value?.alat, AlatJadwal.gym);
    });

    test('pilihan dari HP lain di server tidak tertimpa pilihan lama', () async {
      SharedPreferences.setMockInitialValues({
        'jadwal_mingguan_tersinkron_u1': true,
        'jadwal_mingguan_pilihan_u1': 'cowok|gym',
      });
      final remote = _RemotePalsu()
        ..pilihan = const PilihanJadwal(program: ProgramJadwal.cewek, alat: AlatJadwal.dumbbell);
      final c = wadah(remote: remote);
      await c.read(pilihanJadwalProvider.future);
      await tunggu();

      expect(remote.pilihan?.program, ProgramJadwal.cewek);
      expect(c.read(pilihanJadwalProvider).value?.program, ProgramJadwal.cewek);
    });

    test('centang yang diubah selagi kiriman berjalan tidak hilang', () async {
      final tanggal = DateTime.now();
      final hariIni = kunciTanggal(tanggal);
      SharedPreferences.setMockInitialValues({
        'jadwal_mingguan_tersinkron_u1': true,
        'jadwal_mingguan_centang_u1': '{"$hariIni":["a"]}',
        'jadwal_mingguan_kotor_u1': [hariIni],
      });
      final remote = _RemoteLambat();
      final c = wadah(remote: remote);
      await c.read(centangJadwalProvider.future);
      await tunggu();

      // Kiriman "a" masih tertahan, lalu "b" dicentang.
      await c.read(centangJadwalProvider.notifier).ubah(tanggal, 'b', true);
      remote.lepas();
      await tunggu();

      expect(c.read(centangJadwalProvider).value?[hariIni], {'a', 'b'});
      expect(remote.centang[hariIni], {'a', 'b'});
      expect(await const JadwalMingguanStore().bacaKotor('u1'), isEmpty);
    });

    test('jam pengingat tersimpan dan bisa dimatikan', () async {
      final remote = _RemotePalsu();
      final c = wadah(remote: remote);
      final n = c.read(pilihanJadwalProvider.notifier);
      await n.pilih(const PilihanJadwal(program: ProgramJadwal.cowok, alat: AlatJadwal.gym));
      await n.aturPengingat(18 * 60);
      expect(c.read(pilihanJadwalProvider).value?.menitPengingat, 18 * 60);
      expect(remote.pilihan?.menitPengingat, 18 * 60);
      expect((await const JadwalMingguanStore().bacaPilihan('u1'))?.menitPengingat, 18 * 60);

      await n.aturPengingat(null);
      expect(c.read(pilihanJadwalProvider).value?.menitPengingat, isNull);
      expect(c.read(pilihanJadwalProvider).value?.alat, AlatJadwal.gym);
    });
  });

  group('gabung centang', () {
    test('tanggal belum terkirim memakai isi HP, sisanya isi server', () {
      final hasil = gabungCentang(
        lokal: {
          '2026-12-10': {'hp'},
          '2026-12-11': {'hp-lama'},
        },
        server: {
          '2026-12-10': {'server'},
          '2026-12-11': {'server-baru'},
          '2026-12-09': {'lain'},
        },
        kotor: {'2026-12-10'},
      );
      expect(hasil, {
        '2026-12-10': {'hp'},
        '2026-12-11': {'server-baru'},
        '2026-12-09': {'lain'},
      });
    });

    test('tanggal yang dikosongkan di HP tidak muncul lagi', () {
      final hasil = gabungCentang(
        lokal: {},
        server: {
          '2026-12-10': {'server'},
        },
        kotor: {'2026-12-10'},
      );
      expect(hasil, isEmpty);
    });
  });
}
