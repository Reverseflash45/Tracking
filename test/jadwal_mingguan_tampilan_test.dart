import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tracking/core/supabase/supabase_client_provider.dart';
import 'package:tracking/core/theme/app_theme.dart';
import 'package:tracking/features/program/data/jadwal_mingguan_store.dart';
import 'package:tracking/features/program/domain/jadwal_mingguan.dart';
import 'package:tracking/features/program/presentation/jadwal_mingguan_page.dart';

class _PilihanTetap extends PilihanJadwalController {
  _PilihanTetap(this.nilai);

  final PilihanJadwal? nilai;

  @override
  Future<PilihanJadwal?> build() async => nilai;
}

/// Layar 320 dp dengan huruf 1.3, terang dan gelap. Tiga tombol alat dan
/// tujuh kotak hari adalah bagian yang paling mungkin kepotong.
void main() {
  setUpAll(() => initializeDateFormatting('id_ID', null));
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Object?> gambar(
    WidgetTester tester,
    Brightness kecerahan,
    PilihanJadwal? pilihan,
  ) async {
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          currentUserProvider.overrideWithValue(null),
          pilihanJadwalProvider.overrideWith(() => _PilihanTetap(pilihan)),
        ],
        child: MaterialApp(
          theme: kecerahan == Brightness.dark ? AppTheme.dark() : AppTheme.light(),
          home: const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: JadwalMingguanPage(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    return tester.takeException();
  }

  for (final kecerahan in Brightness.values) {
    testWidgets('belum memilih: pemilih dan tombol simpan muncul ($kecerahan)', (tester) async {
      expect(await gambar(tester, kecerahan, null), isNull);
      expect(find.text('Pakai jadwal ini'), findsOneWidget);
      expect(find.text('Tanpa alat'), findsOneWidget);
    });

    for (final program in ProgramJadwal.values) {
      testWidgets('${program.label} gym muat ($kecerahan)', (tester) async {
        final galat = await gambar(
          tester,
          kecerahan,
          PilihanJadwal(program: program, alat: AlatJadwal.gym),
        );
        expect(galat, isNull);
        expect(find.text('Pakai jadwal ini'), findsNothing);

        // Halaman yang kosong tidak boleh ikut lolos: kartu hari ini harus
        // berisi judul hari dan gerakannya, atau pesan libur di hari Minggu.
        final hari = jadwalHari(program, AlatJadwal.gym, DateTime.now());
        expect(find.text(hari.judul), findsWidgets);
        if (hari.gerakan.isEmpty) {
          expect(find.textContaining('Libur penuh'), findsOneWidget);
        } else {
          expect(find.text(hari.gerakan.first.nama), findsOneWidget);
          expect(find.byType(CheckboxListTile), findsNWidgets(hari.gerakan.length));
        }
      });
    }
  }
}
