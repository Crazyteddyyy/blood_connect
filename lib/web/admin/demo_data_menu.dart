import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/widgets/confirmation_dialog.dart';
import '../../data/demo/demo_donors.dart';
import '../../features/admin/demo_data_seeder.dart';

/// A "Demo data" button for the Donors page: fills the database with pretend
/// donors and activity, or takes it out again. Hidden when there is no real
/// database.
class DemoDataMenu extends StatelessWidget {
  const DemoDataMenu({super.key});

  Future<void> _run(BuildContext context, {required bool load}) async {
    final seeder = context.read<DemoDataSeeder>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await ConfirmationDialog.show(
      context,
      title: load ? 'Load demo data?' : 'Remove demo data?',
      message: load
          ? 'This fills your real database with ${demoDonors.length} pretend '
                'donors (with logins and photos), hospitals, blood stock, '
                'emergency requests, campaigns with pictures, and '
                'appointments. The donors all use the password '
                '$demoPassword. It takes a few minutes.'
          : 'This deletes the pretend donors, their logins, and everything '
                'made for the demo. Real accounts and real data are not '
                'touched.',
      confirmLabel: load ? 'Load demo data' : 'Remove demo data',
      isDestructive: !load,
    );
    if (ok != true || !context.mounted) return;

    final progress = ValueNotifier<(String, int, int)>(('Starting', 0, 1));
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ProgressDialog(
        title: load ? 'Loading demo data' : 'Removing demo data',
        progress: progress,
      ),
    );
    DemoSeedResult result;
    try {
      void tick(String what, int done, int total) =>
          progress.value = (what, done, total);
      result = load
          ? await seeder.load(onProgress: tick)
          : await seeder.remove(onProgress: tick);
    } catch (e) {
      result = DemoSeedResult(failed: 1, firstProblem: '$e');
    }
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    progress.dispose();

    final parts = <String>[
      if (result.done > 0) '${result.done} donors ${load ? 'made' : 'removed'}',
      if (result.skipped > 0)
        '${result.skipped} donors ${load ? 'already there' : 'not found'}',
      ...result.notes.map((n) => load ? '$n made' : n),
      if (result.failed > 0) '${result.failed} failed',
    ];
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 10),
          content: Text(
            [
              parts.isEmpty
                  ? 'Nothing to do.'
                  : '${parts.join(', ')}${load ? '' : ' removed'}.',
              if (result.firstProblem != null) result.firstProblem!,
            ].join(' '),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (!context.read<DemoDataSeeder>().isAvailable) {
      return const SizedBox.shrink();
    }
    return PopupMenuButton<bool>(
      tooltip: 'Fill the database with pretend data',
      onSelected: (load) => _run(context, load: load),
      itemBuilder: (_) => const [
        PopupMenuItem(value: true, child: Text('Load demo data')),
        PopupMenuItem(value: false, child: Text('Remove demo data')),
      ],
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.science_outlined, color: Colors.white, size: 18),
            SizedBox(width: 6),
            Text('Demo data', style: TextStyle(color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

class _ProgressDialog extends StatelessWidget {
  final String title;
  final ValueListenable<(String, int, int)> progress;
  const _ProgressDialog({required this.title, required this.progress});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(title),
        content: ValueListenableBuilder<(String, int, int)>(
          valueListenable: progress,
          builder: (_, p, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(value: p.$3 == 0 ? null : p.$2 / p.$3),
              const SizedBox(height: 12),
              Text(p.$1),
              const SizedBox(height: 4),
              const Text('Please keep this page open.'),
            ],
          ),
        ),
      ),
    );
  }
}
