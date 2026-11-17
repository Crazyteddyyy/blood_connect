import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../features/hospital/hospital_models.dart';
import '../features/hospital/hospital_provider.dart';
import 'widgets/request_widgets.dart';
import 'widgets/stock_level_pill.dart';
import 'widgets/page_banner.dart';

/// Blood bank stock the hospital can see, and a way to ask for units.
class BankPage extends StatelessWidget {
  const BankPage({super.key});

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
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 520),
              child: DataTable(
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
        ),
        const SizedBox(height: 24),
        Text('Your asks', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Card(
          child: orders.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('Nothing asked yet.'),
                )
              : Column(
                  children: [
                    for (final o in orders)
                      ListTile(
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
                      ),
                  ],
                ),
        ),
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
