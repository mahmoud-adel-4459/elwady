DateTime riyadhNow() => DateTime.now().toUtc().add(const Duration(hours: 3));

class DeliverySlot {
  const DeliverySlot({
    required this.id,
    required this.startsAt,
    required this.endsAt,
    this.isAvailable = true,
  });

  factory DeliverySlot.fromJson(Map<String, dynamic> data) => DeliverySlot(
        id: data['id'].toString(),
        startsAt: data['starts_at'] as String,
        endsAt: data['ends_at'] as String,
        isAvailable: data['is_available'] == true,
      );

  final String id;
  final String startsAt;
  final String endsAt;
  final bool isAvailable;

  int _hour(String time) => int.parse(time.substring(0, 2));
  String _clock(String time) {
    final hour = _hour(time) % 12;
    return '${(hour == 0 ? 12 : hour).toString().padLeft(2, '0')}:${time.substring(3, 5)}';
  }

  String _period(String time) => _hour(time) < 12 ? 'ص' : 'م';
  String get startClock => _clock(startsAt);
  String get periodLabel =>
      '${_period(startsAt)} – ${_clock(endsAt)} ${_period(endsAt)}';
  String get label => '$startClock $periodLabel';

  DateTime scheduledAtUtc(DateTime day) => DateTime.utc(day.year, day.month,
          day.day, _hour(startsAt), int.parse(startsAt.substring(3, 5)))
      .subtract(const Duration(hours: 3));

  static const fallback = [
    DeliverySlot(id: '09:00', startsAt: '09:00', endsAt: '12:00'),
    DeliverySlot(id: '12:00', startsAt: '12:00', endsAt: '15:00'),
    DeliverySlot(id: '15:00', startsAt: '15:00', endsAt: '18:00'),
    DeliverySlot(id: '18:00', startsAt: '18:00', endsAt: '21:00'),
  ];
}
