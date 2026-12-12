import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/academic/data/models/task.dart';
import '../../features/academic/presentation/grades_page.dart';
import '../../features/academic/presentation/khs_import_page.dart';
import '../../features/academic/presentation/krs_import_page.dart';
import '../../features/academic/presentation/fokus_page.dart';
import '../../features/academic/presentation/personal_tasks_page.dart';
import '../../features/academic/presentation/recurring_tasks_page.dart';
import '../../features/academic/presentation/schedule_form_page.dart';
import '../../features/academic/presentation/schedule_page.dart';
import '../../features/academic/presentation/task_archive_page.dart';
import '../../features/academic/presentation/task_detail_page.dart';
import '../../features/academic/presentation/task_form_page.dart';
import '../../features/academic/presentation/tasks_page.dart';
import '../../features/assistant/presentation/assistant_page.dart';
import '../../features/assistant/presentation/preset_answers_page.dart';
import '../../features/attendance/presentation/attendance_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/body/presentation/body_profile_form_page.dart';
import '../../features/body/presentation/calorie_page.dart';
import '../../features/body/presentation/progress_photo_page.dart';
import '../../features/calendar/presentation/calendar_page.dart';
import '../../features/document/presentation/document_page.dart';
import '../../features/finance/presentation/finance_page.dart';
import '../../features/finance/presentation/recurring_page.dart';
import '../../features/finance/presentation/transaction_sheet.dart';
import '../../features/goals/presentation/goals_page.dart';
import '../../features/insight/presentation/insight_page.dart';
import '../../features/health/presentation/kesehatan_page.dart';
import '../../features/lainnya/presentation/lainnya_page.dart';
import '../../features/live/presentation/live_workout_page.dart';
import '../../features/routine/presentation/berkala_page.dart';
import '../../features/routine/presentation/routine_page.dart';
import '../../features/run/presentation/run_history_page.dart';
import '../../features/run/presentation/run_tracker_page.dart';
import '../../features/sleep/presentation/sleep_page.dart';
import '../../features/muscle/presentation/muscle_builder_page.dart';
import '../../features/muscle/presentation/muscle_detail_page.dart';
import '../../features/note/presentation/note_editor_page.dart';
import '../../features/note/presentation/note_page.dart';
import '../../features/nutrition/domain/food_log.dart' show Meal;
import '../../features/nutrition/presentation/food_form_sheet.dart';
import '../../features/nutrition/presentation/food_photo_page.dart';
import '../../features/nutrition/presentation/nutrition_page.dart';
import '../../features/program/presentation/bulk_program_page.dart';
import '../../features/program/presentation/jadwal_mingguan_page.dart';
import '../../features/progress/presentation/progress_dashboard_page.dart';
import '../../features/dashboard/presentation/dashboard_page.dart';
import '../../features/profile/presentation/cadangan_page.dart';
import '../../features/profile/presentation/profile_page.dart';
import '../../features/search/presentation/search_page.dart';
import '../../features/workout/presentation/workout_form_page.dart';
import '../../features/workout/presentation/workout_history_page.dart';
import '../../features/workout/presentation/workout_home_page.dart';
import '../../features/workout/presentation/workout_progress_page.dart';
import '../../features/vehicle/presentation/vehicle_detail_page.dart';
import '../../features/vehicle/presentation/vehicle_page.dart';
import '../../features/watchlist/presentation/watchlist_page.dart';
import '../../features/wishlist/presentation/wishlist_page.dart';
import '../../features/wrapped/presentation/wrapped_page.dart';
import '../supabase/supabase_client_provider.dart';
import '../widgets/app_shell.dart';
import '../widgets/buka_saat_muncul.dart';
import 'go_router_refresh_stream.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final client = ref.watch(supabaseClientProvider);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: GoRouterRefreshStream(client.auth.onAuthStateChange),
    redirect: (context, state) {
      final isLoggedIn = client.auth.currentSession != null;
      final isAuthRoute =
          state.matchedLocation == '/login' || state.matchedLocation == '/register';

      if (!isLoggedIn && !isAuthRoute) return '/login';
      if (isLoggedIn && isAuthRoute) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
      GoRoute(path: '/register', builder: (context, state) => const RegisterPage()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => const DashboardPage(),
              routes: [
                GoRoute(
                  path: 'search',
                  builder: (context, state) => const SearchPage(),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/academic/schedule',
              builder: (context, state) => const SchedulePage(),
              routes: [
                // Rute literal harus dideklarasikan sebelum rute berparameter
                // supaya 'new' tidak ikut tertangkap sebagai ':id'.
                GoRoute(
                  path: 'new',
                  builder: (context, state) => const ScheduleFormPage(),
                ),
                GoRoute(
                  path: 'calendar',
                  builder: (context, state) => const CalendarPage(),
                ),
                GoRoute(
                  // Absensi tinggal di cabang Jadwal, bukan Tugas: yang dicatat
                  // di sini adalah pertemuan kuliah, dan pertemuan itu datang
                  // dari jadwal.
                  path: 'attendance',
                  builder: (context, state) => const AttendancePage(),
                ),
                GoRoute(
                  path: 'import',
                  builder: (context, state) => const KrsImportPage(),
                ),
                GoRoute(
                  // Nilai tinggal di cabang Jadwal karena mata kuliahnya lahir
                  // dari sini — bukan karena keduanya soal jadwal.
                  path: 'grades',
                  builder: (context, state) => const GradesPage(),
                  routes: [
                    GoRoute(
                      path: 'import',
                      builder: (context, state) => const KhsImportPage(),
                    ),
                  ],
                ),
                GoRoute(
                  path: ':id/edit',
                  builder: (context, state) =>
                      ScheduleFormPage(scheduleId: state.pathParameters['id']),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/academic/tasks',
              builder: (context, state) => const TasksPage(),
              routes: [
                // Rute literal harus dideklarasikan sebelum rute berparameter
                // supaya tidak ikut tertangkap sebagai ':id'.
                GoRoute(
                  // ?kind=pribadi dipakai halaman Tugas Pribadi supaya tugas
                  // yang dibuat dari sana tidak lahir sebagai tugas kuliah dan
                  // langsung hilang dari daftar tempat tombolnya ditekan.
                  path: 'new',
                  builder: (context, state) => TaskFormPage(
                    kindAwal: TaskKind.fromDb(state.uri.queryParameters['kind']),
                  ),
                ),
                GoRoute(
                  // Tugas pribadi punya halaman sendiri, bukan saringan di
                  // daftar tugas kuliah: keduanya dibuka pada saat yang berbeda.
                  path: 'pribadi',
                  builder: (context, state) => const PersonalTasksPage(),
                ),
                GoRoute(
                  // Arsip menjawab pertanyaan yang berbeda dari daftar tugas:
                  // bukan "apa berikutnya" tapi "mata kuliah ini sudah apa
                  // saja". Susunannya per mata kuliah, bukan per deadline.
                  path: 'arsip',
                  builder: (context, state) => const TaskArchivePage(),
                ),
                GoRoute(
                  path: 'recurring',
                  builder: (context, state) => const RecurringTasksPage(),
                ),
                GoRoute(
                  path: ':id/edit',
                  builder: (context, state) => TaskFormPage(taskId: state.pathParameters['id']),
                ),
                GoRoute(
                  path: ':id/fokus',
                  builder: (context, state) => FokusPage(taskId: state.pathParameters['id']!),
                ),
                GoRoute(
                  path: ':id',
                  builder: (context, state) =>
                      TaskDetailPage(taskId: state.pathParameters['id']!),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/workout',
              builder: (context, state) => const WorkoutHomePage(),
              routes: [
                GoRoute(
                  // Riwayat dipisah dari halaman utama: ratusan sesi tidak
                  // boleh menenggelamkan pintasan alat lainnya.
                  path: 'history',
                  builder: (context, state) => const WorkoutHistoryPage(),
                ),
                GoRoute(
                  path: 'new',
                  // ?from=<id> membuka form berisi salinan sesi tersebut.
                  // ?exercise/&type/&sets/&reps diisi Latihan Terpandu setelah
                  // selesai. `reps` bisa tidak ada kalau tiap setnya berbeda.
                  builder: (context, state) {
                    final query = state.uri.queryParameters;
                    return WorkoutFormPage(
                      repeatSessionId: query['from'],
                      prefillExerciseName: query['exercise'],
                      prefillType: query['type'],
                      prefillSets: int.tryParse(query['sets'] ?? ''),
                      prefillReps: int.tryParse(query['reps'] ?? ''),
                      // ?tanggal=2026-10-04: mencatat latihan yang terlupa.
                      tanggalAwal: DateTime.tryParse(query['tanggal'] ?? ''),
                      // ?daftar=[...]: semua gerakan satu hari dari Jadwal
                      // mingguan.
                      prefillDaftar: PrefillLatihan.decode(query['daftar']),
                    );
                  },
                ),
                GoRoute(
                  path: 'live',
                  builder: (context, state) => const LiveWorkoutPage(),
                ),
                GoRoute(
                  path: 'run',
                  builder: (context, state) => const RunHistoryPage(),
                  routes: [
                    GoRoute(
                      path: 'track',
                      builder: (context, state) => const RunTrackerPage(),
                    ),
                  ],
                ),
                GoRoute(
                  path: 'progress',
                  builder: (context, state) => const WorkoutProgressPage(),
                ),
                GoRoute(
                  path: 'body',
                  builder: (context, state) => const BodyProfileFormPage(),
                ),
                GoRoute(
                  path: 'calories',
                  builder: (context, state) => const CaloriePage(),
                ),
                GoRoute(
                  path: 'photos',
                  builder: (context, state) => const ProgressPhotoPage(),
                ),
                GoRoute(
                  path: 'sleep',
                  builder: (context, state) => const SleepPage(),
                ),
                GoRoute(
                  path: 'nutrition',
                  // ?catat=1 dari tombol "+ Makan" di widget layar utama.
                  builder: (context, state) => BukaSaatMuncul(
                    aktif: state.uri.queryParameters['catat'] == '1',
                    buka: showFoodFormSheet,
                    child: const NutritionPage(),
                  ),
                  routes: [
                    GoRoute(
                      // ?meal=sarapan|makan_siang|... ikut dari form yang
                      // membukanya, supaya waktu makan yang sudah kamu pilih
                      // tidak perlu dipilih ulang.
                      path: 'foto',
                      builder: (context, state) {
                        final meal = state.uri.queryParameters['meal'];
                        return FoodPhotoPage(meal: meal == null ? null : Meal.fromDb(meal));
                      },
                    ),
                  ],
                ),
                GoRoute(
                  path: 'stats',
                  builder: (context, state) => const ProgressDashboardPage(),
                ),
                GoRoute(
                  // Program tinggal di cabang Workout dan memakai mesin yang
                  // sudah ada di sana: template, rest timer, saran overload.
                  path: 'program',
                  builder: (context, state) => const BulkProgramPage(),
                ),
                GoRoute(
                  path: 'jadwal',
                  builder: (context, state) => const JadwalMingguanPage(),
                ),
                GoRoute(
                  path: 'muscle',
                  builder: (context, state) => const MuscleBuilderPage(),
                  routes: [
                    GoRoute(
                      path: ':slug',
                      builder: (context, state) =>
                          MuscleDetailPage(slug: state.pathParameters['slug']!),
                    ),
                  ],
                ),
                GoRoute(
                  path: ':id/edit',
                  builder: (context, state) =>
                      WorkoutFormPage(sessionId: state.pathParameters['id']),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            // Tab Lainnya. Rute pertama jadi tujuan saat tab-nya diketuk; sisanya
            // fitur yang tinggal di cabang ini.
            //
            // Path-nya sengaja tetap '/finance', '/notes', dst. — bukan
            // '/lainnya/finance'. Dibuka dari Beranda (kartu Uang, pintasan),
            // halaman itu ditumpuk di atas Beranda dan tombol kembali pulang ke
            // Beranda; dibuka dari tab Lainnya, kembalinya ke Lainnya.
            GoRoute(
              path: '/lainnya',
              builder: (context, state) => const LainnyaPage(),
            ),
            // Keuangan dulu punya tab sendiri. Sekarang tinggal di sini, dan
            // ringkasannya tetap tampil di kartu Uang di Beranda.
            GoRoute(
              path: '/finance',
              // ?catat=1 dari tombol "+ Uang" di widget layar utama.
              builder: (context, state) => BukaSaatMuncul(
                aktif: state.uri.queryParameters['catat'] == '1',
                buka: showTransactionSheet,
                child: const FinancePage(),
              ),
              routes: [
                GoRoute(
                  path: 'recurring',
                  builder: (context, state) => const RecurringPage(),
                ),
              ],
            ),
            GoRoute(
              path: '/goals',
              builder: (context, state) => const GoalsPage(),
            ),
            GoRoute(
              // Sejajar dengan Keuangan, bukan di dalamnya. Wishlist memang
              // memakai angka keuangan, tapi yang kamu lakukan di sini
              // adalah menginginkan sesuatu — bukan mencatat pengeluaran,
              // dan tidak seharusnya lewat halaman itu dulu.
              path: '/wishlist',
              builder: (context, state) => const WishlistPage(),
            ),
            GoRoute(
              path: '/watchlist',
              builder: (context, state) => const WatchlistPage(),
            ),
            GoRoute(
              path: '/documents',
              builder: (context, state) => const DocumentPage(),
            ),
            GoRoute(
              // Catatan tinggal di Lainnya, bukan di bawah Tugas.
              // Isinya justru hal yang bukan tugas — menaruhnya di sana
              // berarti mengatakan sebaliknya.
              path: '/notes',
              builder: (context, state) => const NotePage(),
              routes: [
                // Rute literal sebelum yang berparameter, supaya 'new'
                // tidak ikut tertangkap sebagai ':id'.
                GoRoute(
                  path: 'new',
                  builder: (context, state) => const NoteEditorPage(),
                ),
                GoRoute(
                  path: ':id',
                  builder: (context, state) =>
                      NoteEditorPage(noteId: state.pathParameters['id']),
                ),
              ],
            ),
            GoRoute(
              // Rutinitas tinggal di Lainnya, bukan di bawah Jadwal
              // Kuliah. Isinya justru hidupmu di luar kelas; kelas cuma
              // ikut ditampilkan supaya harinya terbaca utuh.
              path: '/routine',
              builder: (context, state) => const RoutinePage(),
              routes: [
                GoRoute(
                  path: 'berkala',
                  builder: (context, state) => const BerkalaPage(),
                ),
              ],
            ),
            GoRoute(
              path: '/kesehatan',
              builder: (context, state) => const KesehatanPage(),
            ),
            GoRoute(
              path: '/vehicle',
              builder: (context, state) => const VehiclePage(),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (context, state) =>
                      VehicleDetailPage(vehicleId: state.pathParameters['id']!),
                ),
              ],
            ),
          ]),
        ],
      ),
      // Profil di luar rangka tab: dia berisi setelan, rekap, dan ekspor —
      // dibuka sesekali, bukan tiap hari. Dibuka dari kartu profil di tab
      // Lainnya atau foto profil di Beranda, dan karena berdiri di atas rangka,
      // bar bawahnya ikut menghilang selama kamu di dalamnya. Itu memang yang diinginkan: sedang mengatur app,
      // bukan sedang memakainya.
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfilePage(),
        routes: [
          GoRoute(
            path: 'wrapped',
            builder: (context, state) => const WrappedPage(),
          ),
          GoRoute(
            path: 'cadangan',
            builder: (context, state) => const CadanganPage(),
          ),
          GoRoute(
            path: 'insight',
            builder: (context, state) => const InsightPage(),
          ),
          GoRoute(
            path: 'tanya',
            // Jalur utama: pertanyaan siap pakai yang jawabannya dihitung di
            // HP, tanpa internet. Ketik bebas jadi cabang opsional karena
            // ringkasan datanya dikirim ke AI lewat Edge Function.
            builder: (context, state) => const PresetAnswersPage(),
            routes: [
              GoRoute(
                path: 'bebas',
                builder: (context, state) => const AssistantPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
