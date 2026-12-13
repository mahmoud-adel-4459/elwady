class DeliveryAddress {
  final String id;
  final String label;
  final String address;
  final String? city;
  final String? recipientName;
  final String? phone;

  /// GPS position captured with "استخدم موقعي الحالي", sent to the API with the address.
  final double? latitude;
  final double? longitude;
  const DeliveryAddress(
      {required this.id,
      required this.label,
      required this.address,
      this.city,
      this.recipientName,
      this.phone,
      this.latitude,
      this.longitude});
}
