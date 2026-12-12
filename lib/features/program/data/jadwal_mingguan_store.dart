import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/supabase/supabase_client_provider.dart';
import '../domain/jadwal_mingguan.dart';

/// Program dan alat yang dipilih untuk jadwal mingguan.
class PilihanJadwal {
  const PilihanJadwal({required this.program, required this.alat});

  final ProgramJadwal program;
  final AlatJadwal alat;

  PilihanJadwal copyWith({ProgramJadwal? program, AlatJadwal? alat}) =>
      PilihanJadwal(program: program ?? this.program, alat: alat ?? this.alat);
}

/// Centang yang disimpan cuma sebanyak ini ke belakang. Yang dipakai halaman
/// jadwal cuma minggu berjalan, dan SharedPreferences dibaca utuh tiap app
/// dibuka, jadi tidak ada gunanya menimbun setahun centang di sana.
const kHariCentangDisimpan = 90;

/// Buang tanggal yang lebih tua dari [kHariCentangDisimpan] hari sebelum
/// [hariIni], sekalian tanggal yang isinya kosong.
Map<String, Set<String>> rapikanCentang(
  Map<String, Set<String>> centang,
  DateTime hariIni,
) {
  final batas = kunciTanggal(
    DateTime(hariIni.year, hariIni.month, hariIni.day)
        .subtract(const Duration(days: kHariCentangDisimpan)),
  );
  return {
    for (final e in centang.entries)
      // Format yyyy-MM-dd bisa dibandingkan langsung sebagai teks.
      if (e.value.isNotEmpty && e.key.compareTo(batas) >= 0) e.key: e.value,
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

/// Penyimpanan lokal jadwal mingguan.
///
/// Sengaja di perangkat, bukan tabel Supabase. Isinya cuma pilihan program dan
/// centang harian, bukan catatan latihan. Sesi yang betul-betul mau disimpan
/// tetap dicatat lewat Workout seperti biasa.
///
/// Kuncinya memakai id user supaya dua akun di satu HP tidak saling melihat
/// centang masing-masing.
class JadwalMingguanStore {
  const JadwalMingguanStore();

  String _kunciPilihan(String userId) => 'jadwal_mingguan_pilihan_$userId';
  String _kunciCentang(String userId) => 'jadwal_mingguan_centang_$userId';

  Future<PilihanJadwal?> bacaPilihan(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final isi = prefs.getString(_kunciPilihan(userId));
    if (isi == null) return null;

    final bagian = isi.split('|');
    if (bagian.length != 2) return null;
    final program = ProgramJadwal.fromKey(bagian[0]);
    final alat = AlatJadwal.fromKey(bagian[1]);
    if (program == null || alat == null) return null;
    return PilihanJadwal(program: program, alat: alat);
  }

  Future<void> simpanPilihan(String userId, PilihanJadwal pilihan) async {
    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(
      _kunciPilihan(userId),
      '${pilihan.program.key}|${pilihan.alat.key}',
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
}

final jadwalMingguanStoreProvider = Provider<JadwalMingguanStore>(
  (ref) => const JadwalMingguanStore(),
);

/// Null berarti belum pernah memilih. Halamannya menampilkan pemilih dulu,
/// bukan langsung menebak program.
class PilihanJadwalController extends AsyncNotifier<PilihanJadwal?> {
  @override
  Future<PilihanJadwal?> build() async {
    final user = ref.watch(currentUserProvider);
    if (user == null) return null;
    return ref.watch(jadwalMingguanStoreProvider).bacaPilihan(user.id);
  }

  Future<void> pilih(PilihanJadwal pilihan) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    await ref.read(jadwalMingguanStoreProvider).simpanPilihan(user.id, pilihan);
    state = AsyncData(pilihan);
  }

  Future<void> _antrean = Future.value();

  /// Ganti program atau alat dari pilihan yang paling baru, bukan dari salinan
  /// yang dipegang layar. Penggantian diantrekan, jadi dua ketukan cepat
  /// (program lalu alat) dua-duanya tersimpan.
  Future<void> ganti({ProgramJadwal? program, AlatJadwal? alat}) {
    final giliran = _antrean.then((_) async {
      final sekarang = await future;
      if (sekarang == null) return;
      await pilih(sekarang.copyWith(program: program, alat: alat));
    });
    // Satu penggantian yang gagal jangan sampai menyumbat yang berikutnya.
    _antrean = giliran.catchError((_) {});
    return giliran;
  }
}

final pilihanJadwalProvider =
    AsyncNotifierProvider<PilihanJadwalController, PilihanJadwal?>(
  PilihanJadwalController.new,
);

/// Centang per tanggal: kunci tanggal ke kumpulan kunci gerakan.
class CentangJadwalController extends AsyncNotifier<Map<String, Set<String>>> {
  @override
  Future<Map<String, Set<String>>> build() async {
    final user = ref.watch(currentUserProvider);
    if (user == null) return {};
    final isi = await ref.watch(jadwalMingguanStoreProvider).bacaCentang(user.id);
    return rapikanCentang(isi, DateTime.now());
  }

  Future<void> ubah(DateTime tanggal, String kunci, bool selesai) =>
      _ubahIsi(tanggal, (isi) => selesai ? isi.add(kunci) : isi.remove(kunci));

  Future<void> tandaiSemua(DateTime tanggal, Iterable<String> kunci, bool selesai) =>
      _ubahIsi(tanggal, (isi) => selesai ? isi.addAll(kunci) : isi.removeAll(kunci));

  Future<void> _ubahIsi(DateTime tanggal, void Function(Set<String>) ubahan) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    // Tunggu bacaan milik akun yang sedang masuk. Memakai state.value saat
    // masih memuat bisa menyimpan peta kosong, atau peta akun sebelumnya,
    // di atas centang yang sudah ada.
    final lama = await future;
    final kunciHari = kunciTanggal(tanggal);
    final isi = {...?lama[kunciHari]};
    ubahan(isi);

    final baru = rapikanCentang({...lama, kunciHari: isi}, DateTime.now());
    await ref.read(jadwalMingguanStoreProvider).simpanCentang(user.id, baru);
    state = AsyncData(baru);
  }
}

final centangJadwalProvider =
    AsyncNotifierProvider<CentangJadwalController, Map<String, Set<String>>>(
  CentangJadwalController.new,
);
