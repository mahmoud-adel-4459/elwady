class DeliveryMethod {
  const DeliveryMethod({
    required this.id,
    required this.name,
    required this.price,
  });

  factory DeliveryMethod.fromJson(Map<String, dynamic> data) => DeliveryMethod(
        id: data['id'].toString(),
        name: data['name'] as String,
        price: double.parse(data['price'].toString()),
      );

  final String id;
  final String name;
  final double price;
}
