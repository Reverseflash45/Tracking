import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/notifications/notification_settings_controller.dart';
import '../../../core/supabase/supabase_client_provider.dart';
import '../../../core/notifications/smart_reminders.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hero_header.dart';
import '../../../core/widgets/section_header.dart';
import '../../workout/data/models/workout_session.dart';
import '../../workout/data/rest_day_repository.dart';
import '../../workout/data/workout_repository.dart';
import '../../workout/domain/progressive_overload.dart';
import '../../workout/presentation/overload_suggestion_view.dart';
import '../../workout/presentation/workout_form_page.dart';
import '../../workout/presentation/workout_providers.dart';
import '../data/jadwal_mingguan_store.dart';
import '../domain/catatan_gerakan.dart';
import '../domain/jadwal_mingguan.dart';
import 'review_ai_sheet.dart';

const _color = AppColors.workout;
final _tanggalPendek = DateFormat('d MMM', 'id_ID');

/// Jadwal latihan dengan hari yang tetap, Senin sampai Minggu.
///
/// Halaman ini jawaban untuk "hari ini latihan apa". Centangnya penanda
/// harian. Beban dan rep dicatat sebagai sesi Workout biasa lewat tombol
/// "Catat beban dan rep", supaya Riwayat, streak, rekor, dan saran naik beban
/// ikut terisi dari sumber yang sama.
class JadwalMingguanPage extends ConsumerStatefulWidget {
  const JadwalMingguanPage({super.key});

  @override
  ConsumerState<JadwalMingguanPage> createState() => _JadwalMingguanPageState();
}

class _JadwalMingguanPageState extends ConsumerState<JadwalMingguanPage> {
  /// Hari yang dibuka lewat strip minggu. Null berarti ikut hari ini, jadi
  /// begitu lewat tengah malam yang terbuka ikut pindah.
  int? _hariDipilih;

  late final AppLifecycleListener _siklus;

  /// Pilihan yang sedang dilihat sebelum disimpan pertama kali.
  ProgramJadwal _programDraf = ProgramJadwal.cowok;
  AlatJadwal _alatDraf = AlatJadwal.tanpaAlat;

  @override
  void initState() {
    super.initState();
    // Halaman yang dibiarkan terbuka semalaman harus menghitung ulang tanggal
    // saat app dibuka lagi, supaya centang tidak masuk ke hari kemarin.
    _siklus = AppLifecycleListener(
      onResume: () => setState(() => _hariDipilih = null),
    );
  }

  @override
  void dispose() {
    _siklus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pilihanAsync = ref.watch(pilihanJadwalProvider);
    final centangPerTanggal = ref.watch(centangJadwalProvider).value ?? const {};

    if (pilihanAsync.isLoading && !pilihanAsync.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final tersimpan = pilihanAsync.value;
    final program = tersimpan?.program ?? _programDraf;
    final alat = tersimpan?.alat ?? _alatDraf;
    final minggu = jadwalMinggu(program, alat);

    final now = DateTime.now();
    final hariIni = DateTime(now.year, now.month, now.day);
    final senin = seninMingguIni(hariIni);
    DateTime tanggalKe(int weekday) => senin.add(Duration(days: weekday - 1));

    Set<String> centangPada(int weekday) =>
        centangPerTanggal[kunciTanggal(tanggalKe(weekday))] ?? const {};

    bool tuntas(HariJadwal h) =>
        h.gerakan.isNotEmpty &&
        jumlahSelesai(h, program, alat, centangPada(h.weekday)) == h.gerakan.length;

    final hariIniJadwal = minggu[hariIni.weekday - 1];
    final selesaiHariIni =
        jumlahSelesai(hariIniJadwal, program, alat, centangPada(hariIni.weekday));
    final hariLatihan = minggu.where((h) => h.jenis == JenisHari.latihan).length;
    final hariBergerak = minggu.where((h) => h.gerakan.isNotEmpty).toList();
    final hariTuntas = hariBergerak.where(tuntas).length;

    final hariDibuka = _hariDipilih ?? hariIni.weekday;
    final dibuka = minggu[hariDibuka - 1];

    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          HeroHeader.sub(
            title: 'Jadwal mingguan',
            subtitle: tersimpan == null
                ? 'Pilih program dan alat dulu'
                : 'Hari ini ${hariIniJadwal.judul}  ·  ${program.label}, ${alat.label}',
            color: _color,
            leading: HeroIconButton(
              icon: Icons.arrow_back,
              tooltip: 'Kembali',
              onPressed: () => context.pop(),
            ),
            stats: [
              HeroStatData(
                icon: Icons.calendar_view_week_outlined,
                value: '$hariLatihan×',
                label: 'Latihan',
              ),
              HeroStatData(
                icon: Icons.today_outlined,
                value: hariIniJadwal.gerakan.isEmpty
                    ? 'Libur'
                    : '$selesaiHariIni/${hariIniJadwal.gerakan.length}',
                label: 'Hari ini',
              ),
              HeroStatData(
                icon: Icons.check_circle_outline,
                value: '$hariTuntas/${hariBergerak.length}',
                label: 'Tuntas',
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.xl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader(title: 'Program'),
                _Pemilih<ProgramJadwal>(
                  nilai: ProgramJadwal.values,
                  terpilih: program,
                  label: (p) => p.label,
                  onPilih: (p) => _ganti(tersimpan, program: p),
                ),
                const SizedBox(height: 6),
                _Keterangan(program.keterangan),
                const SizedBox(height: AppSpacing.md),

                const SectionHeader(title: 'Alat'),
                _Pemilih<AlatJadwal>(
                  nilai: AlatJadwal.values,
                  terpilih: alat,
                  label: (a) => a.label,
                  onPilih: (a) => _ganti(tersimpan, alat: a),
                ),
                const SizedBox(height: 6),
                _Keterangan(alat.keterangan),

                if (tersimpan != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  _KartuPengingat(pilihan: tersimpan),
                ],

                if (tersimpan == null) ...[
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: () => simpanAtauKabari(
                      context,
                      ref
                          .read(pilihanJadwalProvider.notifier)
                          .pilih(PilihanJadwal(program: program, alat: alat)),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: _color,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.playlist_add_check),
                    label: const Text('Pakai jadwal ini'),
                  ),
                ],
                const SizedBox(height: AppSpacing.lg),

                const SectionHeader(title: 'Minggu ini'),
                _StripMinggu(
                  minggu: minggu,
                  senin: senin,
                  hariIni: hariIni.weekday,
                  dibuka: hariDibuka,
                  tuntas: tuntas,
                  onPilih: (w) => setState(() => _hariDipilih = w),
                ),
                const SizedBox(height: AppSpacing.md),

                _KartuHari(
                  hari: dibuka,
                  tanggal: tanggalKe(dibuka.weekday),
                  program: program,
                  alat: alat,
                  centang: centangPada(dibuka.weekday),
                  bisaDicentang: tersimpan != null &&
                      !tanggalKe(dibuka.weekday).isAfter(hariIni),
                  belumDipilih: tersimpan == null,
                ),
                if (tersimpan != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: () => bukaReviewAi(context, tersimpan),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _color,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: const Text('Review mingguan AI'),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Centang ikut tersimpan di akunmu, jadi aman kalau ganti HP. '
                  'Beban dan rep dicatat sebagai sesi Workout, jadi Riwayat, '
                  'rekor, dan saran naik beban ikut terisi.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Ganti program atau alat. Sebelum ada pilihan tersimpan, cuma pratinjau.
  /// Setelahnya, langsung disimpan.
  void _ganti(PilihanJadwal? tersimpan, {ProgramJadwal? program, AlatJadwal? alat}) {
    if (tersimpan == null) {
      setState(() {
        _programDraf = program ?? _programDraf;
        _alatDraf = alat ?? _alatDraf;
      });
      return;
    }
    simpanAtauKabari(
      context,
      ref.read(pilihanJadwalProvider.notifier).ganti(program: program, alat: alat),
    );
  }
}

/// Simpanan yang gagal harus kelihatan. Tanpa ini layarnya diam saja dan
/// kamu baru sadar centangnya hilang besok.
Future<void> simpanAtauKabari(BuildContext context, Future<void> simpan) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await simpan;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
  }
}

class _Pemilih<T> extends StatelessWidget {
  const _Pemilih({
    required this.nilai,
    required this.terpilih,
    required this.label,
    required this.onPilih,
  });

  final List<T> nilai;
  final T terpilih;
  final String Function(T) label;
  final ValueChanged<T> onPilih;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<T>(
      segments: [
        for (final v in nilai) ButtonSegment(value: v, label: Text(label(v))),
      ],
      selected: {terpilih},
      onSelectionChanged: (v) => onPilih(v.first),
      showSelectedIcon: false,
    );
  }
}

class _Keterangan extends StatelessWidget {
  const _Keterangan(this.teks);

  final String teks;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        teks,
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// Tujuh kotak hari. Titik di bawah tanggal berarti semua gerakan hari itu
/// sudah dicentang.
class _StripMinggu extends StatelessWidget {
  const _StripMinggu({
    required this.minggu,
    required this.senin,
    required this.hariIni,
    required this.dibuka,
    required this.tuntas,
    required this.onPilih,
  });

  final List<HariJadwal> minggu;
  final DateTime senin;
  final int hariIni;
  final int dibuka;
  final bool Function(HariJadwal) tuntas;
  final ValueChanged<int> onPilih;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Row(
      children: [
        for (final h in minggu) ...[
          if (h.weekday > 1) const SizedBox(width: 6),
          Expanded(
            child: InkWell(
              onTap: () => onPilih(h.weekday),
              borderRadius: BorderRadius.circular(AppTheme.radius),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: dibuka == h.weekday
                      ? _color.withValues(alpha: 0.12)
                      : colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(AppTheme.radius),
                  border: Border.all(
                    color: dibuka == h.weekday
                        ? _color
                        : hariIni == h.weekday
                            ? _color.withValues(alpha: 0.5)
                            : colorScheme.outlineVariant,
                    width: dibuka == h.weekday ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      h.namaHariPendek,
                      style: TextStyle(fontSize: 11, color: colorScheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${senin.add(Duration(days: h.weekday - 1)).day}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: tuntas(h) ? _color : Colors.transparent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _KartuHari extends ConsumerWidget {
  const _KartuHari({
    required this.hari,
    required this.tanggal,
    required this.program,
    required this.alat,
    required this.centang,
    required this.bisaDicentang,
    required this.belumDipilih,
  });

  final HariJadwal hari;
  final DateTime tanggal;
  final ProgramJadwal program;
  final AlatJadwal alat;
  final Set<String> centang;
  final bool bisaDicentang;
  final bool belumDipilih;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colorScheme = Theme.of(context).colorScheme;
    final kunci = [for (final g in hari.gerakan) kunciGerakan(program, alat, g.nama)];
    final selesai = jumlahSelesai(hari, program, alat, centang);
    final semuaSelesai = kunci.isNotEmpty && selesai == kunci.length;
    final controller = ref.read(centangJadwalProvider.notifier);
    final sesi = ref.watch(workoutSessionsProvider).value ?? const <WorkoutSession>[];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        hari.judul,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: _color,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${hari.namaHari}, ${_tanggalPendek.format(tanggal)}',
                        style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                if (kunci.isNotEmpty)
                  Text(
                    '$selesai/${kunci.length}',
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            if (hari.gerakan.isEmpty)
              Text(
                'Libur penuh. Badan tumbuh waktu istirahat, jadi tidur cukup '
                'dan makan sesuai target.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else ...[
              for (var i = 0; i < hari.gerakan.length; i++)
                CheckboxListTile(
                  value: centang.contains(kunci[i]),
                  onChanged: bisaDicentang
                      ? (v) => _simpanLaluTawarkan(
                            context,
                            controller.ubah(tanggal, kunci[i], v ?? false),
                            sebelumnyaSemua: semuaSelesai,
                          )
                      : null,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: _color,
                  title: Text(
                    hari.gerakan[i].nama,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  subtitle: _SubjudulGerakan(
                    takaran: hari.gerakan[i].takaran,
                    catatan: catatanGerakan(hari.gerakan[i].nama, sesi),
                    saran: suggestOverload(hari.gerakan[i].nama, sesi),
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              if (bisaDicentang && hari.jenis == JenisHari.latihan) ...[
                FilledButton.icon(
                  onPressed: () => context.push(_ruteCatat()),
                  style: FilledButton.styleFrom(backgroundColor: _color),
                  icon: const Icon(Icons.edit_note),
                  label: const Text('Catat beban dan rep'),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              if (bisaDicentang)
                OutlinedButton.icon(
                  onPressed: () => _simpanLaluTawarkan(
                    context,
                    controller.tandaiSemua(tanggal, kunci, !semuaSelesai),
                    sebelumnyaSemua: semuaSelesai,
                  ),
                  style: OutlinedButton.styleFrom(foregroundColor: _color),
                  icon: Icon(semuaSelesai ? Icons.undo : Icons.done_all),
                  label: Text(semuaSelesai ? 'Batalkan semua' : 'Tandai selesai semua'),
                )
              else
                Text(
                  belumDipilih
                      ? 'Simpan pilihanmu dulu untuk mulai mencentang.'
                      : 'Belum sampai harinya. Centangnya terbuka di hari itu.',
                  style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
                ),
            ],
          ],
        ),
      ),
    );
  }

  /// Form Workout yang sudah terisi gerakan hari ini.
  String _ruteCatat() => Uri(
        path: '/workout/new',
        queryParameters: {
          'tanggal': kunciTanggal(tanggal),
          'daftar': PrefillLatihan.encode([
            for (final g in hari.gerakan)
              PrefillLatihan(
                nama: g.nama,
                tipe: tebakTipe(g, alat),
                sets: setDariTakaran(g.takaran),
              ),
          ]),
        },
      ).toString();

  /// Simpan centang. Kalau centang itu membuat semua gerakan hari latihan
  /// selesai dan hari itu belum dicatat di Workout, tawarkan untuk
  /// menyimpannya ke catatan, karena centang saja tidak mengisi streak,
  /// Riwayat, maupun rekor.
  Future<void> _simpanLaluTawarkan(
    BuildContext context,
    Future<void> simpan, {
    required bool sebelumnyaSemua,
  }) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await simpan;
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
      return;
    }

    final kunciHari = kunciTanggal(tanggal);
    if (sebelumnyaSemua || hari.jenis != JenisHari.latihan || hari.gerakan.isEmpty) return;
    if (_sudahDitawarkan.contains(kunciHari) || !context.mounted) return;
    final centangBaru = container.read(centangJadwalProvider).value?[kunciHari] ?? const <String>{};
    if (jumlahSelesai(hari, program, alat, centangBaru) != hari.gerakan.length) return;
    final sesi = container.read(workoutSessionsProvider).value;
    // Daftar sesi belum terbaca berarti belum bisa dipastikan hari ini
    // belum dicatat. Lebih baik tidak menawarkan daripada membuat dobel.
    if (sesi == null || hariSudahDicatat(hari, tanggal, sesi)) return;

    _sudahDitawarkan.add(kunciHari);
    final pilihan = await showModalBottomSheet<_SimpanKeCatatan>(
      context: context,
      showDragHandle: true,
      builder: (context) => _TawaranCatatan(judul: hari.judul),
    );
    if (pilihan == null || !context.mounted) return;

    switch (pilihan) {
      case _SimpanKeCatatan.isiAngka:
        await context.push(_ruteCatat());
      case _SimpanKeCatatan.tanpaAngka:
        await _simpanTanpaAngka(container, messenger);
    }
  }

  Future<void> _simpanTanpaAngka(
    ProviderContainer container,
    ScaffoldMessengerState messenger,
  ) async {
    final userId = container.read(currentUserProvider)?.id;
    if (userId == null) return;
    try {
      await container.read(workoutRepositoryProvider).addSession(
            userId: userId,
            sessionDate: tanggal,
            notes: 'Dari jadwal mingguan: ${hari.judul}',
            exercises: entriTanpaAngka(hari, alat),
          );
    } catch (e) {
      _sudahDitawarkan.remove(kunciTanggal(tanggal));
      messenger.showSnackBar(SnackBar(content: Text('Gagal menyimpan ke catatan: $e')));
      return;
    }
    // Sama seperti form Workout: tanda istirahat otomatis di hari itu dibuang
    // karena yang terjadi ternyata latihan.
    try {
      await container
          .read(restDayRepositoryProvider)
          .hapusIstirahatOtomatis(userId: userId, date: tanggal);
      container.invalidate(restDaysProvider);
    } catch (_) {}
    container.invalidate(workoutSessionsProvider);
    messenger.showSnackBar(
      const SnackBar(content: Text('Tersimpan di catatan Workout. Angkanya bisa diisi nanti dari Riwayat.')),
    );
  }
}


/// Tanggal yang sudah ditawari selama app terbuka, supaya membatalkan lalu
/// mencentang lagi tidak memunculkan tawaran yang sama berulang kali.
final _sudahDitawarkan = <String>{};

enum _SimpanKeCatatan { isiAngka, tanpaAngka }

class _TawaranCatatan extends StatelessWidget {
  const _TawaranCatatan({required this.judul});

  final String judul;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '$judul hari ini beres',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Centang belum masuk catatan Workout. Simpan sekarang supaya streak '
              'dan Riwayat ikut terisi. Kalau beban dan repnya diisi, rekor dan '
              'saran naik beban juga jalan.',
              style: TextStyle(fontSize: 13, height: 1.45, color: colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(_SimpanKeCatatan.isiAngka),
              style: FilledButton.styleFrom(backgroundColor: _color),
              icon: const Icon(Icons.edit_note),
              label: const Text('Isi beban dan rep'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(_SimpanKeCatatan.tanpaAngka),
              style: OutlinedButton.styleFrom(foregroundColor: _color),
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Simpan tanpa angka'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Nanti aja'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Takaran dari jadwal, lalu catatan terakhir, rekor, dan target berikutnya
/// kalau gerakan ini pernah dicatat lewat Workout.
class _SubjudulGerakan extends StatelessWidget {
  const _SubjudulGerakan({required this.takaran, required this.catatan, required this.saran});

  final String takaran;
  final CatatanGerakan? catatan;
  final OverloadSuggestion? saran;

  @override
  Widget build(BuildContext context) {
    final redup = Theme.of(context).colorScheme.onSurfaceVariant;
    final c = catatan;
    final s = saran;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(takaran),
        if (c != null) ...[
          const SizedBox(height: 2),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'Terakhir ${labelCatatan(c.terakhir)}',
                style: TextStyle(fontSize: 11, color: redup),
              ),
              if (c.rekorBaru)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: _color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    'Rekor baru',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: _color),
                  ),
                )
              else
                Text(
                  'Rekor ${labelCatatan(c.rekor)}',
                  style: TextStyle(fontSize: 11, color: redup),
                ),
            ],
          ),
        ],
        if (s != null) ...[
          const SizedBox(height: 2),
          Row(
            children: [
              Icon(adviceIcon(s.advice), size: 13, color: _color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '${adviceLabel(s.advice)}: ${s.targetLabel}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: _color,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Jam pengingat harian. Notifikasinya berisi latihan hari itu dan tidak
/// muncul di hari libur penuh atau hari yang semua gerakannya sudah dicentang.
class _KartuPengingat extends ConsumerWidget {
  const _KartuPengingat({required this.pilihan});

  final PilihanJadwal pilihan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final menit = pilihan.menitPengingat;
    final settings = ref.watch(notificationSettingsProvider);
    final nyala = menit != null && settings.nyala(ReminderKind.jadwalWorkout);
    final redup = Theme.of(context).colorScheme.onSurfaceVariant;

    String jam(int m) =>
        '${(m ~/ 60).toString().padLeft(2, '0')}.${(m % 60).toString().padLeft(2, '0')}';

    return Card(
      child: ListTile(
        leading: Icon(
          nyala ? Icons.notifications_active_outlined : Icons.notifications_none,
          color: _color,
        ),
        title: const Text('Pengingat harian', style: TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(
          menit == null
              ? 'Mati. Ketuk untuk pilih jam.'
              : nyala
                  ? 'Tiap jam ${jam(menit)}, isinya latihan hari itu'
                  : 'Jam ${jam(menit)}, tapi notifikasi app sedang mati',
          style: TextStyle(fontSize: 12, color: redup),
        ),
        trailing: Switch(
          value: nyala,
          activeThumbColor: _color,
          onChanged: (v) => v ? _pilihJam(context, ref) : _matikan(context, ref),
        ),
        onTap: () => _pilihJam(context, ref),
      ),
    );
  }

  Future<void> _pilihJam(BuildContext context, WidgetRef ref) async {
    final awal = pilihan.menitPengingat ?? 18 * 60;
    final dipilih = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: awal ~/ 60, minute: awal % 60),
      helpText: 'Jam pengingat latihan',
    );
    if (dipilih == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final settings = ref.read(notificationSettingsProvider.notifier);
    if (!ref.read(notificationSettingsProvider).aktif && !await settings.setAktif(true)) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Izin notifikasi ditolak, jadi pengingatnya tidak bisa muncul.')),
      );
      return;
    }
    if (!ref.read(notificationSettingsProvider).jenisAktif.contains(ReminderKind.jadwalWorkout)) {
      await settings.setJenis(ReminderKind.jadwalWorkout, true);
    }
    if (!context.mounted) return;
    await simpanAtauKabari(
      context,
      ref
          .read(pilihanJadwalProvider.notifier)
          .aturPengingat(dipilih.hour * 60 + dipilih.minute),
    );
  }

  Future<void> _matikan(BuildContext context, WidgetRef ref) =>
      simpanAtauKabari(context, ref.read(pilihanJadwalProvider.notifier).aturPengingat(null));
}
