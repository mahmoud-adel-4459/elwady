import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../core/constants/colors.dart';
import '../models/delivery_slot.dart';

class DeliveryTimePicker extends StatelessWidget {
  const DeliveryTimePicker({
    super.key,
    required this.days,
    required this.date,
    required this.slot,
    required this.slots,
    required this.error,
    required this.onDate,
    required this.onSlot,
    required this.onCalendar,
    required this.onRetry,
  });

  final List<DateTime> days;
  final DateTime? date;
  final DeliverySlot? slot;
  final Future<List<DeliverySlot>>? slots;
  final String? error;
  final ValueChanged<DateTime> onDate;
  final ValueChanged<DeliverySlot> onSlot;
  final VoidCallback onCalendar;
  final VoidCallback onRetry;

  static const accent = AppColors.deerBlood500;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'وقت التوصيل',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                      child: _DeliveryLabel(
                          Icons.calendar_today_outlined, 'اختر اليوم')),
                  IconButton(
                    onPressed: onCalendar,
                    tooltip: 'فتح التقويم',
                    icon: const Icon(Icons.date_range_outlined,
                        size: 19, color: accent),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              SingleChildScrollView(
                key: ValueKey(days.first),
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  for (var i = 0; i < days.length; i++)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: _DeliveryTile(
                        key: ValueKey('delivery-day-$i'),
                        top: DateFormat('EEEE', 'ar').format(days[i]),
                        value: days[i].day.toString(),
                        bottom: DateFormat('MMMM', 'ar').format(days[i]),
                        selected: DateUtils.isSameDay(date, days[i]),
                        onTap: () => onDate(days[i]),
                      ),
                    ),
                ]),
              ),
              const SizedBox(height: 16),
              const _DeliveryLabel(Icons.access_time, 'اختر الساعة'),
              const SizedBox(height: 12),
              if (date == null)
                const Text('اختر اليوم لعرض فترات التوصيل.',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted))
              else
                FutureBuilder<List<DeliverySlot>>(
                  future: slots,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      );
                    }
                    if (snapshot.hasError) {
                      return TextButton(
                        onPressed: onRetry,
                        child: const Text('تعذّر تحميل الفترات. أعد المحاولة'),
                      );
                    }
                    final periods = snapshot.data ?? const <DeliverySlot>[];
                    final now = DateTime.now();
                    bool isAvailable(DeliverySlot period) =>
                        period.isAvailable &&
                        period.scheduledAtUtc(date!).isAfter(now);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (periods.isNotEmpty)
                          SingleChildScrollView(
                            key: ValueKey(date),
                            scrollDirection: Axis.horizontal,
                            child: Row(children: [
                              for (final period in periods)
                                Padding(
                                  padding:
                                      const EdgeInsetsDirectional.only(end: 8),
                                  child: _DeliveryTile(
                                    key: ValueKey(
                                        'delivery-period-${period.id}'),
                                    value: 'من ${period.startLabel}',
                                    secondValue: 'إلى ${period.endLabel}',
                                    selected: slot?.id == period.id,
                                    onTap: isAvailable(period)
                                        ? () => onSlot(period)
                                        : null,
                                  ),
                                ),
                            ]),
                          ),
                        if (!periods.any(isAvailable))
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text('لا توجد مواعيد متاحة لهذا اليوم',
                                style: TextStyle(
                                    fontSize: 13, color: AppColors.textMuted)),
                          ),
                      ],
                    );
                  },
                ),
              if (error case final message?) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: Text(message,
                      style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.error)),
                ),
              ],
            ],
          ),
        ),
      );
}

class _DeliveryLabel extends StatelessWidget {
  const _DeliveryLabel(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(icon, size: 17, color: DeliveryTimePicker.accent),
        const SizedBox(width: 8),
        Expanded(
            child: Text(label,
                style: const TextStyle(fontWeight: FontWeight.w700))),
      ]);
}

class _DeliveryTile extends StatelessWidget {
  const _DeliveryTile({
    super.key,
    this.top,
    required this.value,
    this.secondValue,
    this.bottom,
    required this.selected,
    required this.onTap,
  });

  final String? top;
  final String value;
  final String? secondValue;
  final String? bottom;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final active = onTap != null;
    const accent = DeliveryTimePicker.accent;
    final color = selected ? accent : AppColors.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      enabled: active,
      child: Material(
        color: selected
            ? AppColors.light100
            : active
                ? Colors.white
                : const Color(0xFFF1F1F1),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: selected ? accent : const Color(0xFFE5E5E5)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 78),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (top case final label?)
                    Text(label,
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: color)),
                  for (final line in [
                    value,
                    if (secondValue != null) secondValue!
                  ])
                    Text(line,
                        style: TextStyle(
                            fontSize: secondValue == null ? 21 : 16,
                            fontWeight: FontWeight.w800,
                            decoration:
                                active ? null : TextDecoration.lineThrough,
                            decorationColor: AppColors.error,
                            decorationThickness: 2,
                            color: color)),
                  if (bottom case final label?)
                    Text(label,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: selected ? accent : AppColors.textMuted)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
