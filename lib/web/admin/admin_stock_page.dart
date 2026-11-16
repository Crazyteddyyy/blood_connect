import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../features/admin/admin_provider.dart';
import '../../features/auth/auth_provider.dart';
import '../../features/hospital/hospital_models.dart';
import '../widgets/request_widgets.dart';
import '../widgets/stock_level_pill.dart';

/// The blood bank's stock, one number per blood type. The admin keeps it up
/// to date; hospitals see it on their Blood Bank page.
class AdminStockPage extends StatelessWidget {
  const AdminStockPage({super.key});

  String _admin(BuildContext context) =>
      context.read<AuthProvider>().user?.name ?? 'Admin';

  void _change(BuildContext context, BankStock s, int units) {
    if (units < 0 || units > AdminProvider.maxStockUnits) return;
    context
        .read<AdminProvider>()
        .setStock(s.bloodGroup, units, by: _admin(context));
  }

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

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (admin.stockError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(admin.stockError!,
                style: const TextStyle(color: AppColors.error)),
          ),
        Text('Blood Stock', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          short == 0
              ? 'All 8 blood types are in good supply.'
              : '$short of 8 blood types are low or critical.',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 620),
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Type')),
                  DataColumn(label: Text('Units'), numeric: true),
                  DataColumn(label: Text('Level')),
                  DataColumn(label: Text('Change')),
                ],
                rows: [
                  for (final s in stock)
                    DataRow(cells: [
                      DataCell(BloodTypeTag(s.bloodGroup)),
                      DataCell(Text('${s.units}')),
                      DataCell(StockLevelPill(s.level)),
                      DataCell(Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'One less ${s.bloodGroup}',
                            onPressed: s.units > 0
                                ? () => _change(context, s, s.units - 1)
                                : null,
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          IconButton(
                            tooltip: 'One more ${s.bloodGroup}',
                            onPressed: () => _change(context, s, s.units + 1),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                          TextButton(
                            onPressed: () => _edit(context, s),
                            child: const Text('Set units'),
                          ),
                        ],
                      )),
                    ]),
                ],
              ),
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 12),
          child: Text(
            'Good is 15 or more units, Low is 5 to 14, Critical is under 5. '
            'Hospitals see these numbers.',
            style: TextStyle(color: AppColors.textSecondary),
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
      setState(() => _error =
          'Type a whole number from 0 to ${AdminProvider.maxStockUnits}.');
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
