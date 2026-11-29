import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/hospital/hospital_models.dart';
import '../widgets/request_widgets.dart';
import '../widgets/stock_level_pill.dart';
import '../widgets/page_banner.dart';
import '../widgets/section_card.dart';

/// The blood bank's stock, one number per blood type. The admin keeps it up
/// to date; hospitals see it on their Blood Bank page.
class AdminStockPage extends StatefulWidget {
  const AdminStockPage({super.key});

  @override
  State<AdminStockPage> createState() => _AdminStockPageState();
}

class _AdminStockPageState extends State<AdminStockPage> {
  /// The sections that are open. The stock and the waiting asks start open.
  final _open = <String>{_stockKey, _waitingKey};

  static const _stockKey = 'stock';
  static const _waitingKey = 'waiting';
  static const _answeredKey = 'answered';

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

  String _admin(BuildContext context) =>
      context.read<AuthProvider>().user?.name ?? 'Admin';

  void _change(BuildContext context, BankStock s, int units) {
    if (units < 0 || units > AdminProvider.maxStockUnits) return;
    context.read<AdminProvider>().setStock(
      s.bloodGroup,
      units,
      by: _admin(context),
    );
  }

  void _step(BuildContext context, BankStock s, int change) {
    if (s.units + change < 0 || s.units + change > AdminProvider.maxStockUnits) {
      return;
    }
    context.read<AdminProvider>().adjustStock(
      s.bloodGroup,
      change,
      by: _admin(context),
    );
  }

  void _say(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));

  void _send(BuildContext context, BankOrder o, int units) {
    try {
      context.read<AdminProvider>().sendOrder(o.id, units, by: _admin(context));
      _say(context, 'Sent $units ${o.bloodGroup} to ${_who(o)}.');
    } on StateError catch (e) {
      _say(context, e.message);
    }
  }

  Future<void> _sendSome(BuildContext context, BankOrder o) async {
    final have = context.read<AdminProvider>().stockOf(o.bloodGroup);
    final most = have < o.unitsAsked ? have : o.unitsAsked;
    final units = await showDialog<int>(
      context: context,
      builder: (_) => _SendSomeDialog(order: o, most: most),
    );
    if (units != null && context.mounted) _send(context, o, units);
  }

  static String _who(BankOrder o) =>
      o.hospitalName.isNotEmpty ? o.hospitalName : o.hospitalId;

  Future<void> _edit(BuildContext context, BankStock s) async {
    final units = await showDialog<int>(
      context: context,
      builder: (_) => _SetUnitsDialog(type: s.bloodGroup, units: s.units),
    );
    if (units != null && context.mounted) _change(context, s, units);
  }

  @override
  Widget build(BuildContext context) {
    final admin = context.watch<AdminProvider>();
    final stock = admin.stock;
    final short = stock.where((s) => s.level != StockLevel.good).length;
    final waiting = admin.waitingOrders;
    final answered = admin.bankOrders.where((o) => !o.isWaiting).toList();

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (admin.stockError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              admin.stockError!,
              style: TextStyle(color: AppColors.error),
            ),
          ),
        PageBanner(
          icon: Icons.inventory_2,
          child: Text(
            'Blood Stock',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          short == 0
              ? 'All 8 blood types are in good supply.'
              : '$short of 8 blood types are low or critical.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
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
            minWidth: 560,
            table: DataTable(
              columns: const [
                DataColumn(label: Text('Type')),
                DataColumn(label: Text('Units'), numeric: true),
                DataColumn(label: Text('Level')),
                DataColumn(label: Text('Change')),
              ],
              rows: [
                for (final s in stock)
                  DataRow(
                    cells: [
                      DataCell(BloodTypeTag(s.bloodGroup)),
                      DataCell(Text('${s.units}')),
                      DataCell(StockLevelPill(s.level)),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'One less ${s.bloodGroup}',
                              onPressed: s.units > 0
                                  ? () => _step(context, s, -1)
                                  : null,
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            IconButton(
                              tooltip: 'One more ${s.bloodGroup}',
                              onPressed: () => _step(context, s, 1),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                            TextButton(
                              onPressed: () => _edit(context, s),
                              child: const Text('Set units'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text(
            'Good is 15 or more units, Low is 5 to 14, Critical is under 5. '
            'Hospitals see these numbers.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
        if (admin.orderError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              admin.orderError!,
              style: TextStyle(color: AppColors.error),
            ),
          ),
        _section(
          key: _waitingKey,
          title: 'Waiting for your answer',
          count: waiting.length,
          icon: Icons.hourglass_bottom,
          color: AppColors.info,
          background: AppColors.infoLight,
          emptyText: 'No hospital is waiting for blood.',
          builder: () => Column(
            children: [
              for (final o in waiting)
                _WaitingTile(
                  order: o,
                  inStock: admin.stockOf(o.bloodGroup),
                  onSendAll: () => _send(context, o, o.unitsAsked),
                  onSendSome: () => _sendSome(context, o),
                  onDecline: () {
                    context.read<AdminProvider>().declineOrder(
                      o.id,
                      by: _admin(context),
                    );
                    _say(context, 'Declined the ask from ${_who(o)}.');
                  },
                ),
            ],
          ),
        ),
        _section(
          key: _answeredKey,
          title: 'Answered',
          count: answered.length,
          icon: Icons.task_alt,
          color: AppColors.success,
          background: AppColors.successLight,
          emptyText: 'Nothing answered yet.',
          builder: () => Column(
            children: [
              for (final o in answered.take(10))
                ListTile(
                  leading: BloodTypeTag(o.bloodGroup),
                  title: Text(
                    '${_who(o)}: ${o.unitsAsked} ${o.unitsAsked == 1 ? 'unit' : 'units'}',
                  ),
                  subtitle: Text(timeAgo(o.askedAt)),
                  trailing: Text(
                    o.status == BankOrderStatus.declined
                        ? 'Declined'
                        : 'Sent ${o.unitsOffered}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: o.status == BankOrderStatus.declined
                          ? AppColors.error
                          : AppColors.success,
                    ),
                  ),
                ),
              if (answered.length > 10)
                Padding(
                  padding: EdgeInsets.all(12),
                  child: Text(
                    'Showing the latest 10.',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SetUnitsDialog extends StatefulWidget {
  final String type;
  final int units;
  const _SetUnitsDialog({required this.type, required this.units});

  @override
  State<_SetUnitsDialog> createState() => _SetUnitsDialogState();
}

class _SetUnitsDialogState extends State<_SetUnitsDialog> {
  late final _text = TextEditingController(text: '${widget.units}');
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final n = int.tryParse(_text.text.trim());
    if (n == null || n < 0 || n > AdminProvider.maxStockUnits) {
      setState(
        () => _error =
            'Type a whole number from 0 to ${AdminProvider.maxStockUnits}.',
      );
      return;
    }
    Navigator.pop(context, n);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Units of ${widget.type}'),
      content: SizedBox(
        width: 280,
        child: TextField(
          controller: _text,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: 'Units in stock',
            errorText: _error,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _WaitingTile extends StatelessWidget {
  final BankOrder order;
  final int inStock;
  final VoidCallback onSendAll;
  final VoidCallback onSendSome;
  final VoidCallback onDecline;

  const _WaitingTile({
    required this.order,
    required this.inStock,
    required this.onSendAll,
    required this.onSendSome,
    required this.onDecline,
  });

  // The app theme makes buttons full width. These sit in a row, so they size
  // to their text.
  static const _small = Size(0, 40);

  @override
  Widget build(BuildContext context) {
    final o = order;
    final enough = inStock >= o.unitsAsked;
    final who = o.hospitalName.isNotEmpty ? o.hospitalName : o.hospitalId;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          BloodTypeTag(o.bloodGroup),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 200, maxWidth: 420),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$who asks for ${o.unitsAsked} '
                  '${o.unitsAsked == 1 ? 'unit' : 'units'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${timeAgo(o.askedAt)}. In stock: $inStock.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Tooltip(
            message: enough ? '' : 'Not enough in stock',
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: _small),
              onPressed: enough ? onSendAll : null,
              child: const Text('Send all'),
            ),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(minimumSize: _small),
            onPressed: inStock > 0 ? onSendSome : null,
            child: const Text('Send some'),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: _small),
            onPressed: onDecline,
            child: const Text('Decline'),
          ),
        ],
      ),
    );
  }
}

class _SendSomeDialog extends StatefulWidget {
  final BankOrder order;
  final int most;
  const _SendSomeDialog({required this.order, required this.most});

  @override
  State<_SendSomeDialog> createState() => _SendSomeDialogState();
}

class _SendSomeDialogState extends State<_SendSomeDialog> {
  late int _units = widget.most;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Send ${widget.order.bloodGroup} units'),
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
            onPressed: _units < widget.most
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
          child: const Text('Send'),
        ),
      ],
    );
  }
}
