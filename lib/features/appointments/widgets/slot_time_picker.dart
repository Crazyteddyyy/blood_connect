import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../appointment_feed.dart';
import '../appointment_model.dart';
import '../appointment_repository.dart';

/// The time list on the Book and Reschedule screens. A time that is full is
/// greyed out and says "Full". A time with 1 or 2 places left says "2 left".
/// The numbers change live as other donors book.
///
/// Without a live feed (tests, offline) every time is open. The server checks
/// again when the donor confirms, so this list is a hint, not the rule.
class SlotTimePicker extends StatefulWidget {
  final String centreId;
  final DateTime day;

  /// The times to offer, like `10:00 AM`.
  final List<String> times;
  final String value;
  final ValueChanged<String> onChanged;

  /// Told when the whole day becomes full, or stops being full.
  final ValueChanged<bool>? onDayFull;
  final InputDecoration decoration;

  const SlotTimePicker({
    super.key,
    required this.centreId,
    required this.day,
    required this.times,
    required this.value,
    required this.onChanged,
    required this.decoration,
    this.onDayFull,
  });

  /// Shown on a time with this many places or fewer.
  static const nearlyFull = 2;

  /// Places left in a slot that has [taken] donors. Never below 0.
  static int placesLeft(int taken) =>
      (AppointmentSlots.capacity - taken).clamp(0, AppointmentSlots.capacity);

  @override
  State<SlotTimePicker> createState() => _SlotTimePickerState();
}

class _SlotTimePickerState extends State<SlotTimePicker> {
  StreamSubscription<Map<int, int>>? _sub;
  Map<int, int> _counts = {};
  bool? _dayFull;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(SlotTimePicker old) {
    super.didUpdateWidget(old);
    if (old.centreId != widget.centreId || old.day != widget.day) {
      _counts = {};
      _listen();
    }
  }

  void _listen() {
    _sub?.cancel();
    _sub = null;
    final feed = appointmentFeedOf(context);
    if (feed == null) return;
    _sub = feed.slotCounts(widget.centreId, widget.day).listen(
      (counts) {
        if (!mounted) return;
        setState(() => _counts = counts);
      },
      onError: (Object _) {}, // no numbers: every time stays open
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  int _left(String time) => SlotTimePicker.placesLeft(
    _counts[atTime(widget.day, time).millisecondsSinceEpoch] ?? 0,
  );

  @override
  Widget build(BuildContext context) {
    final open = [
      for (final t in widget.times)
        if (_left(t) > 0) t,
    ];
    final dayFull = widget.times.isNotEmpty && open.isEmpty;

    // After this frame: move off a time that just filled up, and tell the
    // screen whether the whole day is full.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_dayFull != dayFull) {
        _dayFull = dayFull;
        widget.onDayFull?.call(dayFull);
      }
      if (open.isNotEmpty && !open.contains(widget.value)) {
        widget.onChanged(open.first);
      }
    });

    final current = widget.times.contains(widget.value) ? widget.value : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          // A new key when the day, the centre or the choice moves, so the
          // list is built again.
          key: ValueKey(
            '${widget.centreId}-${widget.day}-$current-${open.length}',
          ),
          initialValue: current,
          isExpanded: true,
          decoration: widget.decoration,
          items: [for (final t in widget.times) _item(t)],
          onChanged: (v) {
            if (v != null) widget.onChanged(v);
          },
        ),
        if (dayFull)
          Padding(
            padding: const EdgeInsets.only(top: 8, left: 4),
            child: Text(
              'This day is full. Please pick another day.',
              style: TextStyle(color: AppColors.error, fontSize: 13),
            ),
          ),
      ],
    );
  }

  DropdownMenuItem<String> _item(String time) {
    final left = _left(time);
    final full = left == 0;
    final nearly = !full && left <= SlotTimePicker.nearlyFull;
    return DropdownMenuItem<String>(
      value: time,
      enabled: !full,
      child: Row(
        children: [
          Expanded(
            child: Text(
              time,
              style: TextStyle(
                color: full ? AppColors.disabled : AppColors.textPrimary,
              ),
            ),
          ),
          if (full)
            Text(
              'Full',
              style: TextStyle(
                color: AppColors.disabled,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            )
          else if (nearly)
            Text(
              '$left left',
              style: TextStyle(
                color: AppColors.warning,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }
}
