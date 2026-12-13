import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tracking/core/domain/antrean_terbaru.dart';

void main() {
  test(
    'kerja tidak tumpang tindih dan isi lama yang menunggu dilewati',
    () async {
      final pintu = Completer<void>();
      final dijalankan = <int>[];
      var sedangJalan = 0;
      var palingBanyak = 0;

      final antrean = AntreanTerbaru<int>((isi) async {
        sedangJalan++;
        palingBanyak = sedangJalan > palingBanyak ? sedangJalan : palingBanyak;
        dijalankan.add(isi);
        if (isi == 1) await pintu.future;
        sedangJalan--;
      });

      final pertama = antrean.tambah(1);
      final kedua = antrean.tambah(2);
      final ketiga = antrean.tambah(3);
      pintu.complete();
      await Future.wait([pertama, kedua, ketiga]);

      expect(dijalankan, [1, 3]);
      expect(palingBanyak, 1);
    },
  );

  test('kerja yang gagal tidak menahan isi berikutnya', () async {
    final dijalankan = <int>[];
    final galat = <Object>[];
    await runZonedGuarded(() async {
      final antrean = AntreanTerbaru<int>((isi) async {
        dijalankan.add(isi);
        if (isi == 1) throw StateError('gagal');
      });
      await antrean.tambah(1);
      await antrean.tambah(2);
    }, (e, _) => galat.add(e));

    expect(dijalankan, [1, 2]);
    expect(galat, hasLength(1));
  });
}
