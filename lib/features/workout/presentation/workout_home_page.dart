import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/hero_header.dart';
import '../../../core/widgets/menu_list.dart';
import '../../../core/widgets/section_header.dart';
import '../../program/data/jadwal_mingguan_store.dart';
import '../../program/domain/jadwal_mingguan.dart';
import '../data/models/workout_session.dart';
import '../data/rest_day_repository.dart';
import 'rest_day_card.dart';
import 'ringkasan_workout.dart';
import 'tujuh_hari_card.dart';
import 'workout_providers.dart';

/// Halaman utama Workout: pintu masuk ke semua alat, bukan tempat menumpuk
/// catatan.
///
/// Riwayat dipindah ke halamannya sendiri. Setahun latihan itu bisa 400 baris,
/// dan menaruhnya di bawah tombol-tombol utama membuat semua alat lain
/// tenggelam — kamu harus menggulir melewati ratusan sesi cuma untuk membuka
/// Nutrisi.
class WorkoutHomePage extends ConsumerWidget {
  const WorkoutHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions = ref.watch(workoutSessionsProvider).value ?? const <WorkoutSession>[];
    final restDays = ref.watch(restDaysProvider).value ?? const <RestDay>[];
    final jadwal = ref.watch(pilihanJadwalProvider).value;
    final centangJadwal = ref.watch(centangJadwalProvider).value ?? const {};

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await context.push('/workout/new');
          ref.invalidate(workoutSessionsProvider);
        },
        icon: const Icon(Icons.add),
        label: const Text('Workout'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(workoutSessionsProvider);
          ref.invalidate(restDaysProvider);
        },
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            HeroHeader(
              title: 'Workout',
              subtitle: 'Latihan, lari, nutrisi, dan tidur',
              color: AppColors.workout,
              trailing: HeroIconButton(
                icon: Icons.show_chart,
                tooltip: 'Lihat progress',
                onPressed: () => context.push('/workout/progress'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.md,
                96,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const KartuStreak(),
                  const SizedBox(height: AppSpacing.md),
                  const RestDayCard(),
                  const SizedBox(height: AppSpacing.md),
                  const TujuhHariCard(),
                  const SizedBox(height: AppSpacing.md),
                  const KartuSesiTerakhir(),
                  const SizedBox(height: AppSpacing.md),
                  const HeatmapLatihan(),
                  const SizedBox(height: AppSpacing.md),
                  const StatistikBulanWorkout(),
                  const SizedBox(height: AppSpacing.lg),

                  // Dikelompokkan menurut apa yang sedang kamu cari.
                  //
                  // Cabang ini menampung 14 halaman, sementara empat tab lain
                  // menampung 6, 6, 4, dan 1. Bar bawah bilang kelimanya
                  // setara; isinya bilang yang satu ini jauh lebih berat. Itu
                  // tidak apa-apa — asal begitu masuk, isinya tidak
                  // ditumpahkan sekaligus sebagai sebelas ubin seragam.
                  //
                  // "Nutrisi" dan "Tidur" dulu berdiri sederet dengan "Lari"
                  // dan "Muscle Builder", warnanya sama, ukurannya sama. Tidak
                  // ada yang memberi tahu bahwa dua yang pertama diisi tiap
                  // hari dan dua yang terakhir dibuka sesekali.
                  const SectionHeader(
                    title: 'Latihan',
                    icon: Icons.fitness_center_outlined,
                    color: AppColors.workout,
                  ),
                  MenuList(
                    items: [
                      MenuItemData(
                        icon: Icons.calendar_view_week_outlined,
                        label: 'Jadwal mingguan',
                        rute: '/workout/jadwal',
                        warna: AppColors.workout,
                        keterangan: _keteranganJadwal(jadwal, centangJadwal),
                      ),
                      MenuItemData(
                        icon: Icons.history,
                        label: 'Riwayat latihan',
                        rute: '/workout/history',
                        warna: AppColors.workout,
                        keterangan: _keteranganRiwayat(sessions.length + restDays.length),
                      ),
                      const MenuItemData(
                        icon: Icons.directions_run,
                        label: 'Lari',
                        rute: '/workout/run',
                        warna: AppColors.workout,
                      ),
                      const MenuItemData(
                        icon: Icons.videocam_outlined,
                        label: 'Latihan terpandu',
                        rute: '/workout/live',
                        warna: AppColors.workout,
                        keterangan: 'Dipandu hitungan dan waktu istirahat',
                      ),
                      const MenuItemData(
                        icon: Icons.trending_up,
                        label: 'Program naik berat',
                        rute: '/workout/program',
                        warna: AppColors.workout,
                        keterangan: 'Latihan di kos, versi punya kursi & tanpa kursi',
                      ),
                      const MenuItemData(
                        icon: Icons.sports_gymnastics,
                        label: 'Muscle Builder',
                        rute: '/workout/muscle',
                        warna: AppColors.workout,
                        keterangan: 'Panduan latihan per kelompok otot',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  const SectionHeader(
                    title: 'Catatan harian',
                    icon: Icons.event_repeat_outlined,
                    color: AppColors.priorityMedium,
                  ),
                  const MenuList(
                    items: [
                      MenuItemData(
                        icon: Icons.restaurant_menu,
                        label: 'Nutrisi',
                        rute: '/workout/nutrition',
                        warna: AppColors.priorityMedium,
                        keterangan: 'Makan, minum, dan kalori hari ini',
                      ),
                      MenuItemData(
                        icon: Icons.bedtime_outlined,
                        label: 'Tidur',
                        rute: '/workout/sleep',
                        warna: AppColors.priorityMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),

                  const SectionHeader(
                    title: 'Ukuran & Progres',
                    icon: Icons.insights,
                    color: AppColors.dashboard,
                  ),
                  const MenuList(
                    items: [
                      MenuItemData(
                        icon: Icons.insights,
                        label: 'Progres',
                        rute: '/workout/stats',
                        warna: AppColors.dashboard,
                        keterangan: 'Grafik berat badan, nutrisi, dan latihan',
                      ),
                      MenuItemData(
                        icon: Icons.accessibility_new,
                        label: 'Profil tubuh',
                        rute: '/workout/body',
                        warna: AppColors.dashboard,
                        keterangan: 'Tinggi, berat, dan target',
                      ),
                      MenuItemData(
                        icon: Icons.local_fire_department,
                        label: 'Kalkulator kalori',
                        rute: '/workout/calories',
                        warna: AppColors.dashboard,
                        keterangan: 'Kebutuhan kalori dan makro harian',
                      ),
                      MenuItemData(
                        icon: Icons.photo_camera_outlined,
                        label: 'Foto progres',
                        rute: '/workout/photos',
                        warna: AppColors.dashboard,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Isi latihan hari ini langsung di keterangan baris, jadi tidak perlu membuka
/// halamannya cuma untuk tahu hari ini Push atau libur.
String _keteranganJadwal(PilihanJadwal? pilihan, Map<String, Set<String>> centang) {
  if (pilihan == null) return 'Senin sampai Minggu, versi cowok dan cewek';

  final sekarang = DateTime.now();
  final hari = jadwalHari(pilihan.program, pilihan.alat, sekarang);
  if (hari.gerakan.isEmpty) return 'Hari ini ${hari.judul}';

  final selesai = jumlahSelesai(
    hari,
    pilihan.program,
    pilihan.alat,
    centang[kunciTanggal(sekarang)] ?? const {},
  );
  return 'Hari ini ${hari.judul}, $selesai dari ${hari.gerakan.length} selesai';
}

/// Jumlah catatan jadi keterangan baris, bukan kartu tersendiri. Angkanya
/// berguna untuk tahu sudah ada isinya atau belum, tapi tidak cukup penting
/// untuk memakan satu blok utuh di layar.
String _keteranganRiwayat(int jumlah) =>
    jumlah == 0 ? 'Belum ada catatan' : '$jumlah catatan tersimpan';
