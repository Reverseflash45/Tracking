import 'dart:async';

/// Menjalankan [kerja] satu per satu, dan hanya untuk isi paling baru.
///
/// Kalau isi baru masuk saat kerja sebelumnya masih jalan, isi itu menunggu.
/// Kalau ada beberapa yang menunggu, hanya yang terakhir yang dijalankan,
/// karena isi lama sudah tidak berlaku. Dengan begitu kerja yang lebih lama
/// tidak bisa selesai belakangan dan menimpa hasil yang lebih baru.
class AntreanTerbaru<T> {
  AntreanTerbaru(this.kerja);

  final Future<void> Function(T isi) kerja;

  T? _menunggu;
  var _adaYangMenunggu = false;
  Future<void>? _berjalan;

  /// Selesai setelah isi ini, atau isi yang lebih baru, sudah dijalankan.
  Future<void> tambah(T isi) {
    _menunggu = isi;
    _adaYangMenunggu = true;
    return _berjalan ??= _jalankan();
  }

  Future<void> _jalankan() async {
    try {
      while (_adaYangMenunggu) {
        final isi = _menunggu as T;
        _menunggu = null;
        _adaYangMenunggu = false;
        try {
          await kerja(isi);
        } catch (e, st) {
          // Tetap dilaporkan, tapi isi berikutnya jangan ikut tertahan.
          Zone.current.handleUncaughtError(e, st);
        }
      }
    } finally {
      _berjalan = null;
    }
  }
}
