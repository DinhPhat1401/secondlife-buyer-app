import 'dart:async';

import 'package:flutter/material.dart';

class InspectionDeadlineCountdown extends StatefulWidget {
  final DateTime deadline;
  final VoidCallback? onExpired;

  const InspectionDeadlineCountdown({
    super.key,
    required this.deadline,
    this.onExpired,
  });

  @override
  State<InspectionDeadlineCountdown> createState() =>
      _InspectionDeadlineCountdownState();
}

class _InspectionDeadlineCountdownState
    extends State<InspectionDeadlineCountdown> {
  Timer? _timer;
  bool _expiredCallbackSent = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(covariant InspectionDeadlineCountdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deadline != widget.deadline) {
      _expiredCallbackSent = false;
      _startTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (_remaining.inSeconds <= 0 && !_expiredCallbackSent) {
        _expiredCallbackSent = true;
        _timer?.cancel();
        widget.onExpired?.call();
      }
    });
  }

  Duration get _remaining {
    final difference = widget.deadline.toLocal().difference(DateTime.now());
    return difference.isNegative ? Duration.zero : difference;
  }

  String get _formattedRemaining {
    final remaining = _remaining;
    final days = remaining.inDays;
    final hoursValue = days > 0 ? remaining.inHours % 24 : remaining.inHours;
    final hours = hoursValue.toString().padLeft(2, '0');
    final minutes = (remaining.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (remaining.inSeconds % 60).toString().padLeft(2, '0');
    final time = '$hours:$minutes:$seconds';
    return days > 0 ? '$days ngày $time' : time;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expired = _remaining == Duration.zero;
    return Text(
      expired
          ? 'Đã hết hạn · đang cập nhật trạng thái đơn'
          : 'Còn lại $_formattedRemaining',
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: expired ? const Color(0xFFB91C1C) : const Color(0xFF9A3412),
      ),
    );
  }
}
