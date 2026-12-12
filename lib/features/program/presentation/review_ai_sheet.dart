import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../assistant/data/assistant_repository.dart';
import '../../workout/presentation/workout_providers.dart';
import '../data/jadwal_mingguan_store.dart';
import '../domain/review_mingguan.dart';

const _color = AppColors.workout;

Future<void> bukaReviewAi(BuildContext context, PilihanJadwal pilihan) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _ReviewSheet(pilihan: pilihan),
    );

/// Review mingguan lewat fungsi "tanya" yang sama dengan halaman Tanya, jadi
/// key Gemini tetap di Supabase dan tidak ada fungsi baru yang harus dipasang.
class _ReviewSheet extends ConsumerStatefulWidget {
  const _ReviewSheet({required this.pilihan});

  final PilihanJadwal pilihan;

  @override
  ConsumerState<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends ConsumerState<_ReviewSheet> {
  bool _memuat = false;
  String? _jawaban;
  String? _galat;

  Future<void> _minta() async {
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final sesi = await ref.read(workoutSessionsProvider.future);
      final centang = await ref.read(centangJadwalProvider.future);
      final konteks = konteksReviewMingguan(
        program: widget.pilihan.program,
        alat: widget.pilihan.alat,
        centang: centang,
        sesi: sesi,
        now: DateTime.now(),
      );
      final jawaban = await ref
          .read(assistantRepositoryProvider)
          .tanya(question: kPertanyaanReviewMingguan, context: konteks);
      if (mounted) setState(() => _jawaban = jawaban);
    } on AssistantException catch (e) {
      if (mounted) setState(() => _galat = e.message);
    } catch (_) {
      if (mounted) setState(() => _galat = 'Gagal minta review. Cek koneksi lalu coba lagi.');
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final redup = Theme.of(context).colorScheme.onSurfaceVariant;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Review mingguan AI', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Yang dikirim ke AI cuma ringkasan jadwal minggu ini, centangnya, '
              'dan angka beban atau rep gerakan di jadwal. Catatan lain tidak ikut.',
              style: TextStyle(fontSize: 12, color: redup),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_jawaban != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: SelectableText(_jawaban!),
                ),
              ),
            if (_galat != null)
              Text(_galat!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: _memuat ? null : _minta,
              style: FilledButton.styleFrom(backgroundColor: _color),
              icon: _memuat
                  ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.auto_awesome_outlined),
              label: Text(_jawaban == null ? 'Minta review' : 'Minta lagi'),
            ),
          ],
        ),
      ),
    );
  }
}
