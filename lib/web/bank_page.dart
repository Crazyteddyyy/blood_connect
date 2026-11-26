import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../features/hospital/hospital_models.dart';
import '../features/hospital/hospital_provider.dart';
import 'widgets/request_widgets.dart';
import 'widgets/stock_level_pill.dart';
import 'widgets/page_banner.dart';
import 'widgets/section_card.dart';

/// Blood bank stock the hospital can see, and a way to ask for units.
class BankPage extends StatefulWidget {
  const BankPage({super.key});

  @override
  State<BankPage> createState() => _BankPageState();
}

class _BankPageState extends State<BankPage> {
  static const _stockKey = 'stock';
  static const _waitingKey = 'waiting';
  static const _answeredKey = 'answered';

  /// The sections that are open. The lists are short, so all start open.
  final _open = <String>{_stockKey, _waitingKey, _answeredKey};

  Widget _section({
    required String key,
    required String title,
    required int count,
    required IconData icon,
    required Color color,
    required Color background,
    required String emptyText,
    required Widget Function() builder,
  }) {
    final open = _open.contains(key);
    return SectionCard(
      title: title,
      count: count,
      icon: icon,
      color: color,
      background: background,
      open: open,
      emptyText: emptyText,
      onToggle: () => setState(() => open ? _open.remove(key) : _open.add(key)),
      builder: builder,
    );
  }

  Widget _orderTile(BankOrder o) => ListTile(
    leading: BloodTypeTag(o.bloodGroup),
    title: Text(
      'Asked for ${o.unitsAsked} '
      '${o.unitsAsked == 1 ? 'unit' : 'units'}',
    ),
    subtitle: Text(timeAgo(o.askedAt)),
    trailing: Text(
      o.isWaiting
          ? 'Waiting for the blood bank'
          : o.status == BankOrderStatus.declined
          ? 'Declined'
          : o.unitsOffered == 0
          ? 'None available'
          : o.isFull
          ? 'Bank can send all'
          : 'Bank can send ${o.unitsOffered}',
      style: TextStyle(
        fontWeight: FontWeight.w600,
        color: o.isWaiting
            ? AppColors.info
            : o.status == BankOrderStatus.declined
            ? AppColors.error
            : o.isFull
            ? AppColors.success
            : o.unitsOffered == 0
            ? AppColors.error
            : AppColors.warning,
      ),
    ),
  );

  Future<void> _ask(BuildContext context, String type) async {
    final units = await showDialog<int>(
      context: context,
      builder: (_) => _AskDialog(type: type),
    );
    if (units == null || !context.mounted) return;
    final order = context.read<HospitalProvider>().askBank(type, units);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(_reply(order))));
  }

  static String _reply(BankOrder o) {
    if (o.isWaiting) {
      return 'Ask sent. The blood bank will answer here.';
    }
    if (o.unitsOffered == 0) {
      return 'Blood bank has no ${o.bloodGroup} to send right now.';
    }
    return o.isFull
        ? 'Blood bank can send all ${o.unitsAsked} units of ${o.bloodGroup}.'
        : 'Blood bank can send ${o.unitsOffered} of ${o.unitsAsked} units '
              'of ${o.bloodGroup}.';
  }

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HospitalProvider>();
    final stock = h.bankStock;
    final short = stock.where((s) => s.level != StockLevel.good).length;
    final orders = h.bankOrders;
    final waiting = [
      for (final o in orders)
        if (o.isWaiting) o,
    ];
    final answered = [
      for (final o in orders)
        if (!o.isWaiting) o,
    ];

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageBanner(
          icon: Icons.bloodtype,
          child: Text(
            'Blood Bank',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const Text('Pusat Darah Negara · stock shared with your hospital'),
        const SizedBox(height: 16),
        if (short > 0)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.warningLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('$short of 8 blood types are low or critical.'),
                ),
              ],
            ),
          ),
        _section(
          key: _stockKey,
          title: 'Stock by blood type',
          count: stock.length,
          icon: Icons.inventory_2_outlined,
          color: short == 0 ? AppColors.success : AppColors.warning,
          background: short == 0
              ? AppColors.successLight
              : AppColors.warningLight,
          emptyText: 'No stock yet.',
          builder: () => SectionTable(
            minWidth: 520,
            table: DataTable(
              columns: const [
                DataColumn(label: Text('Type')),
                DataColumn(label: Text('Units'), numeric: true),
                DataColumn(label: Text('Level')),
                DataColumn(label: Text('')),
              ],
              rows: [
                for (final s in stock)
                  DataRow(
                    cells: [
                      DataCell(BloodTypeTag(s.bloodGroup)),
                      DataCell(Text('${s.units}')),
                      DataCell(StockLevelPill(s.level)),
                      DataCell(
                        OutlinedButton(
                          onPressed: () => _ask(context, s.bloodGroup),
                          child: const Text('Ask for units'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        if (orders.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nothing asked yet.'),
            ),
          )
        else ...[
          _section(
            key: _waitingKey,
            title: 'Waiting for the blood bank',
            count: waiting.length,
            icon: Icons.hourglass_bottom,
            color: AppColors.info,
            background: AppColors.infoLight,
            emptyText: 'Nothing is waiting.',
            builder: () =>
                Column(children: [for (final o in waiting) _orderTile(o)]),
          ),
          _section(
            key: _answeredKey,
            title: 'Answered',
            count: answered.length,
            icon: Icons.task_alt,
            color: AppColors.success,
            background: AppColors.successLight,
            emptyText: 'No answers yet.',
            builder: () =>
                Column(children: [for (final o in answered) _orderTile(o)]),
          ),
        ],
      ],
    );
  }
}

class _AskDialog extends StatefulWidget {
  final String type;
  const _AskDialog({required this.type});

  @override
  State<_AskDialog> createState() => _AskDialogState();
}

class _AskDialogState extends State<_AskDialog> {
  int _units = 3;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Ask for ${widget.type} units'),
      content: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.outlined(
            tooltip: 'Fewer units',
            onPressed: _units > 1 ? () => setState(() => _units--) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 56,
            child: Text(
              '$_units',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          IconButton.outlined(
            tooltip: 'More units',
            onPressed: _units < HospitalProvider.maxUnitsPerAsk
                ? () => setState(() => _units++)
                : null,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _units),
          child: const Text('Send ask'),
        ),
      ],
    );
  }
}
