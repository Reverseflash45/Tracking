import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../assistant/data/assistant_repository.dart';
import '../data/models/workout_session.dart';
import '../domain/review_sesi.dart';
import 'workout_providers.dart';

const _color = AppColors.workout;

/// Jawaban yang sudah didapat selama app terbuka, per sesi. Membuka ulang
/// review sesi yang sama tidak perlu minta ke AI lagi.
final _jawabanTersimpan = <String, String>{};

Future<void> bukaReviewSesi(BuildContext context, WorkoutSession sesi) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _ReviewSesiSheet(sesi: sesi),
);

/// Review satu sesi lewat fungsi "tanya" yang sama dengan halaman Tanya dan
/// review mingguan, jadi key Gemini tetap di Supabase.
class _ReviewSesiSheet extends ConsumerStatefulWidget {
  const _ReviewSesiSheet({required this.sesi});

  final WorkoutSession sesi;

  @override
  ConsumerState<_ReviewSesiSheet> createState() => _ReviewSesiSheetState();
}

class _ReviewSesiSheetState extends ConsumerState<_ReviewSesiSheet> {
  bool _memuat = false;
  late String? _jawaban = _jawabanTersimpan[widget.sesi.id];
  String? _galat;

  Future<void> _minta() async {
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      final semua = await ref.read(workoutSessionsProvider.future);
      final jawaban = await ref
          .read(assistantRepositoryProvider)
          .tanya(question: kPertanyaanReviewSesi, context: konteksReviewSesi(widget.sesi, semua));
      _jawabanTersimpan[widget.sesi.id] = jawaban;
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
            const Text('Review sesi AI', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Yang dikirim ke AI cuma isi sesi ini, catatan sesinya kalau ada, '
              'dan angka terakhir serta rekor gerakan yang sama sebelum sesi ini.',
              style: TextStyle(fontSize: 12, color: redup),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_jawaban != null)
              Card(
                child: Padding(padding: const EdgeInsets.all(AppSpacing.md), child: SelectableText(_jawaban!)),
              ),
            if (_galat != null) Text(_galat!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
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
