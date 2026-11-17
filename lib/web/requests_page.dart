import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../features/hospital/hospital_models.dart';
import '../features/hospital/hospital_provider.dart';
import 'hospital_shell.dart';
import 'request_detail_panel.dart';
import 'widgets/request_widgets.dart';
import 'widgets/page_banner.dart';

enum RequestFilter { active, past, all }

/// Every request this hospital has posted, as a sortable table.
class RequestsPage extends StatefulWidget {
  /// The request whose details are open.
  final String? selectedId;
  final ValueChanged<String> onSelect;

  const RequestsPage({super.key, this.selectedId, required this.onSelect});

  @override
  State<RequestsPage> createState() => _RequestsPageState();
}

enum _SortBy { type, needed, posted }

class _RequestsPageState extends State<RequestsPage> {
  RequestFilter _filter = RequestFilter.active;
  _SortBy _sortBy = _SortBy.posted;
  bool _ascending = false; // newest first

  List<HospitalRequest> _rows(HospitalProvider h) {
    final base = switch (_filter) {
      RequestFilter.active => h.activeRequests,
      RequestFilter.past => h.pastRequests,
      RequestFilter.all => h.requests,
    };
    final list = [...base];
    int cmp(HospitalRequest a, HospitalRequest b) => switch (_sortBy) {
      _SortBy.type => a.bloodGroup.compareTo(b.bloodGroup),
      _SortBy.needed => a.donorsNeeded.compareTo(b.donorsNeeded),
      _SortBy.posted => a.postedAt.compareTo(b.postedAt),
    };
    list.sort((a, b) => _ascending ? cmp(a, b) : cmp(b, a));
    return list;
  }

  void _sort(_SortBy by, bool ascending) => setState(() {
    _sortBy = by;
    _ascending = ascending;
  });

  @override
  Widget build(BuildContext context) {
    final h = context.watch<HospitalProvider>();
    final rows = _rows(h);
    final sortIndex = switch (_sortBy) {
      _SortBy.type => 0,
      _SortBy.needed => 1,
      _SortBy.posted => 3,
    };

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        if (context.watch<HospitalProvider>().syncError != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              context.watch<HospitalProvider>().syncError!,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        PageBanner(
          icon: Icons.emergency,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Emergency Requests',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              FilledButton.icon(
                onPressed: () => HospitalShell.newRequest(context),
                icon: const Icon(Icons.add),
                label: const Text('New Request'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SegmentedButton<RequestFilter>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: RequestFilter.active,
              label: Text('Active (${h.activeRequests.length})'),
            ),
            ButtonSegment(
              value: RequestFilter.past,
              label: Text('Past (${h.pastRequests.length})'),
            ),
            const ButtonSegment(value: RequestFilter.all, label: Text('All')),
          ],
          selected: {_filter},
          onSelectionChanged: (s) => setState(() => _filter = s.first),
        ),
        const SizedBox(height: 12),
        ..._layout(
          context,
          table: Card(
            child: rows.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(switch (_filter) {
                      RequestFilter.active => 'No active requests.',
                      RequestFilter.past => 'No past requests yet.',
                      RequestFilter.all => 'No requests yet.',
                    }),
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 720),
                      child: DataTable(
                        showCheckboxColumn: false,
                        sortColumnIndex: sortIndex,
                        sortAscending: _ascending,
                        columns: [
                          DataColumn(
                            label: const Text('Type'),
                            onSort: (_, asc) => _sort(_SortBy.type, asc),
                          ),
                          DataColumn(
                            label: const Text('Needed'),
                            numeric: true,
                            onSort: (_, asc) => _sort(_SortBy.needed, asc),
                          ),
                          const DataColumn(label: Text('Urgency')),
                          DataColumn(
                            label: const Text('Posted'),
                            onSort: (_, asc) => _sort(_SortBy.posted, asc),
                          ),
                          const DataColumn(label: Text('Progress')),
                          const DataColumn(label: Text('Status')),
                        ],
                        rows: [
                          for (final r in rows)
                            DataRow(
                              selected: r.id == widget.selectedId,
                              color: WidgetStateProperty.resolveWith(
                                (s) => s.contains(WidgetState.selected)
                                    ? AppColors.errorLight
                                    : null,
                              ),
                              onSelectChanged: (_) => widget.onSelect(r.id),
                              cells: [
                                DataCell(BloodTypeTag(r.bloodGroup)),
                                DataCell(Text('${r.donorsNeeded}')),
                                DataCell(Text(r.urgency.label)),
                                DataCell(Text(timeAgo(r.postedAt))),
                                DataCell(RequestProgress(r)),
                                DataCell(StatusPill(r.status)),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  /// Table on the left and details on the right when the window is wide,
  /// stacked when it is not.
  List<Widget> _layout(BuildContext context, {required Widget table}) {
    final id = widget.selectedId;
    if (id == null) return [table];
    final detail = RequestDetailPanel(key: ValueKey(id), requestId: id);
    final wide = MediaQuery.sizeOf(context).width >= 1300;
    if (wide) {
      return [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 5, child: table),
            const SizedBox(width: 16),
            Expanded(flex: 4, child: detail),
          ],
        ),
      ];
    }
    return [table, const SizedBox(height: 16), detail];
  }
}
