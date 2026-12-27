/// A group the parlour made for its customers, such as VIP. A customer can be
/// in any number of them.
class CustomerGroup {
  final int id;
  final String name;

  /// How many active customers are in it.
  final int count;

  const CustomerGroup({required this.id, required this.name, this.count = 0});

  factory CustomerGroup.fromMap(Map<String, dynamic> map) => CustomerGroup(
        id: map['id'] as int,
        name: map['name'] as String,
        count: map['count'] as int? ?? 0,
      );
}
