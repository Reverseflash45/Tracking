import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_client_provider.dart';
import '../domain/jadwal_mingguan.dart';

/// Program, alat, dan jam pengingat yang dipilih untuk jadwal mingguan.
class PilihanJadwal {
  const PilihanJadwal({
    required this.program,
    required this.alat,
    this.menitPengingat,
  });

  final ProgramJadwal program;
  final AlatJadwal alat;

  /// Menit dari tengah malam untuk pengingat harian, mis. 1080 = 18:00.
  /// Null berarti pengingatnya mati.
  final int? menitPengingat;

  PilihanJadwal copyWith({ProgramJadwal? program, AlatJadwal? alat}) => PilihanJadwal(
        program: program ?? this.program,
        alat: alat ?? this.alat,
        menitPengingat: menitPengingat,
      );

  /// Terpisah dari [copyWith] karena null di sini artinya "matikan", bukan
  /// "biarkan seperti sebelumnya".
  PilihanJadwal denganPengingat(int? menit) =>
      PilihanJadwal(program: program, alat: alat, menitPengingat: menit);

  @override
  bool operator ==(Object other) =>
      other is PilihanJadwal &&
      other.program == program &&
      other.alat == alat &&
      other.menitPengingat == menitPengingat;

  @override
  int get hashCode => Object.hash(program, alat, menitPengingat);
}

/// Centang yang disimpan cuma sebanyak ini ke belakang, di HP maupun yang
/// diambil dari server. Halaman jadwal cuma memakai minggu berjalan, dan
/// review mingguan melihat empat minggu terakhir.
const kHariCentangDisimpan = 90;

String _batasCentang(DateTime hariIni) => kunciTanggal(
      DateTime(hariIni.year, hariIni.month, hariIni.day)
          .subtract(const Duration(days: kHariCentangDisimpan)),
    );

/// Buang tanggal yang lebih tua dari [kHariCentangDisimpan] hari sebelum
/// [hariIni], sekalian tanggal yang isinya kosong.
Map<String, Set<String>> rapikanCentang(
  Map<String, Set<String>> centang,
  DateTime hariIni,
) {
  final batas = _batasCentang(hariIni);
  return {
    for (final e in centang.entries)
      // Format yyyy-MM-dd bisa dibandingkan langsung sebagai teks.
      if (e.value.isNotEmpty && e.key.compareTo(batas) >= 0) e.key: e.value,
  };
}

/// Gabungkan centang di HP dengan yang ada di server.
///
/// Tanggal yang belum terkirim ([kotor]) memakai isi HP, karena itu ubahan
/// terbaru yang server belum tahu. Tanggal lain memakai isi server, supaya
/// centang dari HP lain ikut muncul dan yang dibatalkan di HP lain ikut hilang.
Map<String, Set<String>> gabungCentang({
  required Map<String, Set<String>> lokal,
  required Map<String, Set<String>> server,
  required Set<String> kotor,
}) {
  return {
    for (final e in server.entries)
      if (!kotor.contains(e.key)) e.key: {...e.value},
    for (final tanggal in kotor)
      if (lokal[tanggal]?.isNotEmpty ?? false) tanggal: {...lokal[tanggal]!},
  };
}

/// SharedPreferences bisa menolak menulis tanpa melempar error, cukup
/// mengembalikan false. Kalau itu dibiarkan, layar terlihat tersimpan padahal
/// hilang begitu app ditutup.
class GagalMenyimpanJadwal implements Exception {
  const GagalMenyimpanJadwal();

  @override
  String toString() => 'Pilihan jadwal gagal disimpan di HP ini';
}

/// Salinan lokal jadwal mingguan.
///
/// Tetap ada walau datanya sekarang juga disimpan di Supabase: centang di
/// gym tanpa sinyal harus tetap jalan, dan halaman jadwal harus langsung
/// terbuka tanpa menunggu server.
///
/// Kuncinya memakai id user supaya dua akun di satu HP tidak saling melihat
/// centang masing-masing.
class JadwalMingguanStore {
  const JadwalMingguanStore();

  String _kunciPilihan(String userId) => 'jadwal_mingguan_pilihan_$userId';
  String _kunciCentang(String userId) => 'jadwal_mingguan_centang_$userId';
  String _kunciKotor(String userId) => 'jadwal_mingguan_kotor_$userId';
  String _kunciPilihanKotor(String userId) => 'jadwal_mingguan_pilihan_kotor_$userId';
  String _kunciTersinkron(String userId) => 'jadwal_mingguan_tersinkron_$userId';
  String _kunciPilihanTersinkron(String userId) =>
      'jadwal_mingguan_pilihan_tersinkron_$userId';

  Future<PilihanJadwal?> bacaPilihan(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final isi = prefs.getString(_kunciPilihan(userId));
    if (isi == null) return null;

    // "cowok|gym" dari versi 1.5.0, atau "cowok|gym|1080" kalau ada jam
    // pengingat.
    final bagian = isi.split('|');
    if (bagian.length != 2 && bagian.length != 3) return null;
    final program = ProgramJadwal.fromKey(bagian[0]);
    final alat = AlatJadwal.fromKey(bagian[1]);
    if (program == null || alat == null) return null;
    final menit = bagian.length == 3 ? int.tryParse(bagian[2]) : null;
    return PilihanJadwal(
      program: program,
      alat: alat,
      menitPengingat: menit != null && menit >= 0 && menit < 24 * 60 ? menit : null,
    );
  }

  Future<void> simpanPilihan(String userId, PilihanJadwal pilihan) async {
    final prefs = await SharedPreferences.getInstance();
    final menit = pilihan.menitPengingat;
    final ok = await prefs.setString(
      _kunciPilihan(userId),
      [pilihan.program.key, pilihan.alat.key, if (menit != null) '$menit'].join('|'),
    );
    if (!ok) throw const GagalMenyimpanJadwal();
  }

  Future<Map<String, Set<String>>> bacaCentang(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final isi = prefs.getString(_kunciCentang(userId));
    if (isi == null) return {};
    try {
      final peta = jsonDecode(isi) as Map<String, dynamic>;
      return {
        for (final e in peta.entries)
          e.key: {for (final k in e.value as List) k as String},
      };
    } catch (_) {
      // Isi rusak cukup dianggap kosong, jangan sampai halamannya ikut gagal.
      return {};
    }
  }

  Future<void> simpanCentang(String userId, Map<String, Set<String>> centang) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(
      _kunciCentang(userId),
      jsonEncode({for (final e in centang.entries) e.key: e.value.toList()}),
    );
    if (!ok) throw const GagalMenyimpanJadwal();
  }

  /// Tanggal yang centangnya berubah di HP tapi belum sampai ke server.
  Future<Set<String>> bacaKotor(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return {...?prefs.getStringList(_kunciKotor(userId))};
  }

  Future<void> simpanKotor(String userId, Set<String> tanggal) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setStringList(_kunciKotor(userId), tanggal.toList()..sort());
    if (!ok) throw const GagalMenyimpanJadwal();
  }

  Future<bool> pilihanKotor(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kunciPilihanKotor(userId)) ?? false;
  }

  Future<void> tandaiPilihanKotor(String userId, bool kotor) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kunciPilihanKotor(userId), kotor);
  }

  /// Sudah pernah berhasil sinkron sekali. Sebelum itu, semua isi HP dari
  /// versi lama dianggap belum terkirim supaya ikut naik ke server.
  Future<bool> sudahTersinkron(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kunciTersinkron(userId)) ?? false;
  }

  Future<void> tandaiTersinkron(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kunciTersinkron(userId), true);
  }

  /// Penanda terpisah untuk pilihan program. Kalau ikut penanda centang,
  /// pilihan lama di HP tidak pernah naik begitu centang selesai sinkron.
  Future<bool> pilihanSudahTersinkron(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_kunciPilihanTersinkron(userId)) ?? false;
  }

  Future<void> tandaiPilihanTersinkron(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kunciPilihanTersinkron(userId), true);
  }
}

final jadwalMingguanStoreProvider = Provider<JadwalMingguanStore>(
  (ref) => const JadwalMingguanStore(),
);

/// Sisi server jadwal mingguan.
abstract class JadwalMingguanRemote {
  Future<PilihanJadwal?> ambilPilihan(String userId);

  Future<void> simpanPilihan(String userId, PilihanJadwal pilihan);

  /// Centang mulai tanggal [sejak] (yyyy-MM-dd).
  Future<Map<String, Set<String>>> ambilCentang(String userId, String sejak);

  /// Samakan isi satu tanggal di server dengan [kunci].
  Future<void> gantiCentang(String userId, String tanggal, Set<String> kunci);
}

class SupabaseJadwalMingguanRemote implements JadwalMingguanRemote {
  SupabaseJadwalMingguanRemote(this._client);

  final SupabaseClient _client;

  @override
  Future<PilihanJadwal?> ambilPilihan(String userId) async {
    final baris = await _client
        .from('jadwal_mingguan_pilihan')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    if (baris == null) return null;
    final program = ProgramJadwal.fromKey(baris['program'] as String?);
    final alat = AlatJadwal.fromKey(baris['alat'] as String?);
    if (program == null || alat == null) return null;
    return PilihanJadwal(
      program: program,
      alat: alat,
      menitPengingat: (baris['menit_pengingat'] as num?)?.toInt(),
    );
  }

  @override
  Future<void> simpanPilihan(String userId, PilihanJadwal pilihan) async {
    await _client.from('jadwal_mingguan_pilihan').upsert({
      'user_id': userId,
      'program': pilihan.program.key,
      'alat': pilihan.alat.key,
      'menit_pengingat': pilihan.menitPengingat,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  }

  @override
  Future<Map<String, Set<String>>> ambilCentang(String userId, String sejak) async {
    final baris = (await _client
            .from('jadwal_mingguan_centang')
            .select('tanggal, kunci')
            .eq('user_id', userId)
            .gte('tanggal', sejak)) as List;
    final hasil = <String, Set<String>>{};
    for (final b in baris.cast<Map<String, dynamic>>()) {
      final tanggal = (b['tanggal'] as String).substring(0, 10);
      hasil.putIfAbsent(tanggal, () => {}).add(b['kunci'] as String);
    }
    return hasil;
  }

  @override
  Future<void> gantiCentang(String userId, String tanggal, Set<String> kunci) async {
    final ada = ((await _client
            .from('jadwal_mingguan_centang')
            .select('kunci')
            .eq('user_id', userId)
            .eq('tanggal', tanggal)) as List)
        .map((b) => (b as Map)['kunci'] as String)
        .toSet();

    final tambah = kunci.difference(ada);
    final hapus = ada.difference(kunci);
    if (tambah.isNotEmpty) {
      await _client.from('jadwal_mingguan_centang').upsert(
        [
          for (final k in tambah) {'user_id': userId, 'tanggal': tanggal, 'kunci': k},
        ],
        onConflict: 'user_id,tanggal,kunci',
        ignoreDuplicates: true,
      );
    }
    if (hapus.isNotEmpty) {
      await _client
          .from('jadwal_mingguan_centang')
          .delete()
          .eq('user_id', userId)
          .eq('tanggal', tanggal)
          .inFilter('kunci', hapus.toList());
    }
  }
}

final jadwalMingguanRemoteProvider = Provider<JadwalMingguanRemote>(
  (ref) => SupabaseJadwalMingguanRemote(ref.watch(supabaseClientProvider)),
);

/// Server boleh gagal kapan saja: tanpa sinyal, atau tabelnya belum dibuat
/// karena migrasi 0030 belum dijalankan. Dua-duanya cukup berarti "pakai isi
/// HP dulu", jadi kegagalannya tidak dilempar ke layar.
Future<bool> _cobaServer(Future<void> Function() kerja) async {
  try {
    await kerja();
    return true;
  } catch (e) {
    debugPrint('Sinkron jadwal mingguan tertunda: $e');
    return false;
  }
}

/// Antrean sederhana: kerja berikutnya baru jalan setelah yang sebelumnya
/// selesai, dan satu kerja yang gagal tidak menyumbat yang berikutnya.
class _Antrean {
  Future<void> _ekor = Future.value();

  Future<T> tambah<T>(Future<T> Function() kerja) {
    final giliran = _ekor.then((_) => kerja());
    _ekor = giliran.then((_) {}, onError: (_) {});
    return giliran;
  }
}

/// Null berarti belum pernah memilih. Halamannya menampilkan pemilih dulu,
/// bukan langsung menebak program.
class PilihanJadwalController extends AsyncNotifier<PilihanJadwal?> {
  var _antrean = _Antrean();

  @override
  Future<PilihanJadwal?> build() async {
    final user = ref.watch(currentUserProvider);
    if (user == null) return null;
    _antrean = _Antrean();
    final lokal = await ref.watch(jadwalMingguanStoreProvider).bacaPilihan(user.id);
    // Halaman langsung tampil dari isi HP; server menyusul di belakang.
    unawaited(_antrean.tambah(() => _sinkron(user.id)));
    return lokal;
  }

  bool _masihAkun(String userId) => ref.mounted && ref.read(currentUserProvider)?.id == userId;

  Future<void> _sinkron(String userId) async {
    if (!_masihAkun(userId)) return;
    final store = ref.read(jadwalMingguanStoreProvider);
    final remote = ref.read(jadwalMingguanRemoteProvider);
    final lokal = await store.bacaPilihan(userId);

    Future<void> kirim(PilihanJadwal pilihan) async {
      if (await _cobaServer(() => remote.simpanPilihan(userId, pilihan))) {
        await store.tandaiPilihanKotor(userId, false);
        await store.tandaiPilihanTersinkron(userId);
      }
    }

    if (lokal != null && await store.pilihanKotor(userId)) return kirim(lokal);

    PilihanJadwal? server;
    if (!await _cobaServer(() async => server = await remote.ambilPilihan(userId))) return;
    final dariServer = server;
    if (dariServer == null) {
      // Server masih kosong: pilihan dari versi lama naik sekali. Kalau server
      // sudah punya isi, isi server yang dipakai supaya pilihan baru dari HP
      // lain tidak tertimpa.
      if (lokal != null && !await store.pilihanSudahTersinkron(userId)) await kirim(lokal);
      return;
    }
    await store.tandaiPilihanTersinkron(userId);
    if (dariServer == lokal || !_masihAkun(userId)) return;
    await store.simpanPilihan(userId, dariServer);
    if (_masihAkun(userId)) state = AsyncData(dariServer);
  }

  Future<void> pilih(PilihanJadwal pilihan) => _antrean.tambah(() => _simpan(pilihan));

  Future<void> _simpan(PilihanJadwal pilihan) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    final store = ref.read(jadwalMingguanStoreProvider);
    await store.simpanPilihan(user.id, pilihan);
    await store.tandaiPilihanKotor(user.id, true);
    state = AsyncData(pilihan);

    final remote = ref.read(jadwalMingguanRemoteProvider);
    if (await _cobaServer(() => remote.simpanPilihan(user.id, pilihan))) {
      await store.tandaiPilihanKotor(user.id, false);
    }
  }

  /// Ganti program atau alat dari pilihan yang paling baru, bukan dari salinan
  /// yang dipegang layar. Penggantian diantrekan, jadi dua ketukan cepat
  /// (program lalu alat) dua-duanya tersimpan.
  Future<void> ganti({ProgramJadwal? program, AlatJadwal? alat}) => _antrean.tambah(() async {
        final sekarang = await future;
        if (sekarang == null) return;
        await _simpan(sekarang.copyWith(program: program, alat: alat));
      });

  /// Pasang atau matikan (null) jam pengingat harian.
  Future<void> aturPengingat(int? menit) => _antrean.tambah(() async {
        final sekarang = await future;
        if (sekarang == null) return;
        await _simpan(sekarang.denganPengingat(menit));
      });
}

final pilihanJadwalProvider =
    AsyncNotifierProvider<PilihanJadwalController, PilihanJadwal?>(
  PilihanJadwalController.new,
);

/// Centang per tanggal: kunci tanggal ke kumpulan kunci gerakan.
class CentangJadwalController extends AsyncNotifier<Map<String, Set<String>>> {
  /// Ubahan di HP diantrekan sendiri supaya dua ketukan cepat tidak saling
  /// menimpa, tanpa harus menunggu kiriman ke server.
  var _lokal = _Antrean();
  var _server = _Antrean();

  @override
  Future<Map<String, Set<String>>> build() async {
    final user = ref.watch(currentUserProvider);
    if (user == null) return {};
    _lokal = _Antrean();
    _server = _Antrean();
    final isi = await ref.watch(jadwalMingguanStoreProvider).bacaCentang(user.id);
    unawaited(_server.tambah(() => _sinkron(user.id)));
    return rapikanCentang(isi, DateTime.now());
  }

  bool _masihAkun(String userId) => ref.mounted && ref.read(currentUserProvider)?.id == userId;

  /// Kirim tanggal yang belum terkirim, lalu ambil isi server.
  Future<void> _sinkron(String userId) async {
    if (!_masihAkun(userId)) return;
    final store = ref.read(jadwalMingguanStoreProvider);
    final remote = ref.read(jadwalMingguanRemoteProvider);
    final sekarang = DateTime.now();
    final batas = _batasCentang(sekarang);

    final lokal = rapikanCentang(await store.bacaCentang(userId), sekarang);
    final pertamaKali = !await store.sudahTersinkron(userId);
    final kotor = {
      ...await store.bacaKotor(userId),
      // Centang dari versi sebelum ada sinkron ikut naik ke server sekali.
      if (pertamaKali) ...lokal.keys,
    }..removeWhere((t) => t.compareTo(batas) < 0);

    final terkirim = <String, Set<String>>{};
    for (final tanggal in kotor) {
      final isi = lokal[tanggal] ?? const <String>{};
      final ok = await _cobaServer(() => remote.gantiCentang(userId, tanggal, isi));
      if (ok) terkirim[tanggal] = isi;
    }
    await _lepasKotor(
      userId,
      terkirim,
      gagal: kotor.difference(terkirim.keys.toSet()),
    );
    if (terkirim.length < kotor.length) return;

    Map<String, Set<String>> server = const {};
    if (!await _cobaServer(() async => server = await remote.ambilCentang(userId, batas))) {
      return;
    }
    await store.tandaiTersinkron(userId);
    if (!_masihAkun(userId)) return;

    await _lokal.tambah(() async {
      // Baca ulang: ubahan yang masuk selama kiriman di atas berjalan sudah
      // tersimpan di HP dan tercatat kotor, jadi tidak boleh tertimpa.
      final gabungan = rapikanCentang(
        gabungCentang(
          lokal: await store.bacaCentang(userId),
          server: server,
          kotor: await store.bacaKotor(userId),
        ),
        DateTime.now(),
      );
      await store.simpanCentang(userId, gabungan);
      if (_masihAkun(userId)) state = AsyncData(gabungan);
    });
  }

  Future<void> ubah(DateTime tanggal, String kunci, bool selesai) =>
      _ubahIsi(tanggal, (isi) => selesai ? isi.add(kunci) : isi.remove(kunci));

  Future<void> tandaiSemua(DateTime tanggal, Iterable<String> kunci, bool selesai) =>
      _ubahIsi(tanggal, (isi) => selesai ? isi.addAll(kunci) : isi.removeAll(kunci));

  Future<void> _ubahIsi(DateTime tanggal, void Function(Set<String>) ubahan) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    final store = ref.read(jadwalMingguanStoreProvider);
    final kunciHari = kunciTanggal(tanggal);

    await _lokal.tambah(() async {
      // Tunggu bacaan milik akun yang sedang masuk. Memakai state.value saat
      // masih memuat bisa menyimpan peta kosong, atau peta akun sebelumnya,
      // di atas centang yang sudah ada.
      await future;
      final lama = state.value ?? const <String, Set<String>>{};
      final isi = {...?lama[kunciHari]};
      ubahan(isi);

      final baru = rapikanCentang({...lama, kunciHari: isi}, DateTime.now());
      // Tanda belum terkirim disimpan dulu. Kalau app mati di antara dua
      // tulisan ini, paling banyak tanggal itu dikirim ulang, bukan centang
      // barunya ditimpa isi server.
      final kotorLama = await store.bacaKotor(user.id);
      await store.simpanKotor(user.id, {...kotorLama, kunciHari});
      try {
        await store.simpanCentang(user.id, baru);
      } catch (_) {
        // Centangnya gagal tersimpan, jadi tandanya dikembalikan. Kalau
        // dibiarkan, sinkron berikutnya mengirim centang lama tanggal itu
        // dan bisa menimpa yang lebih baru di server.
        try {
          await store.simpanKotor(user.id, kotorLama);
        } catch (_) {}
        rethrow;
      }
      state = AsyncData(baru);
    });

    // Kiriman ke server diantrekan di belakang, layar tidak menunggunya.
    unawaited(_server.tambah(() async {
      if (!_masihAkun(user.id)) return;
      final remote = ref.read(jadwalMingguanRemoteProvider);
      final terbaru = (await store.bacaCentang(user.id))[kunciHari] ?? const <String>{};
      if (await _cobaServer(() => remote.gantiCentang(user.id, kunciHari, terbaru))) {
        await _lepasKotor(user.id, {kunciHari: terbaru});
      }
    }));
  }

  /// Hapus tanda kotor hanya untuk tanggal yang isinya di HP masih sama
  /// dengan yang barusan terkirim. Kalau sempat diubah lagi selama kiriman
  /// berjalan, tanggal itu tetap kotor supaya tidak tertimpa isi server.
  /// Jalan di antrean lokal agar tidak menyela ubahan yang sedang disimpan.
  Future<void> _lepasKotor(
    String userId,
    Map<String, Set<String>> terkirim, {
    Set<String> gagal = const {},
  }) {
    final store = ref.read(jadwalMingguanStoreProvider);
    return _lokal.tambah(() async {
      final sekarang = await store.bacaCentang(userId);
      final kotor = {...await store.bacaKotor(userId), ...gagal};
      terkirim.forEach((tanggal, isi) {
        if (setEquals(sekarang[tanggal] ?? const <String>{}, isi)) kotor.remove(tanggal);
      });
      await store.simpanKotor(userId, kotor);
    });
  }
}

final centangJadwalProvider =
    AsyncNotifierProvider<CentangJadwalController, Map<String, Set<String>>>(
  CentangJadwalController.new,
);
