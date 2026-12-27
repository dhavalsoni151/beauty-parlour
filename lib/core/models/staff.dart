/// Someone who works at the parlour. They don't have an account in the app.
class Staff {
  final int? id;
  final String name;
  final String? phone;

  /// Their share of the services they do, in percent. Zero for none.
  final double commission;
  final bool isActive;
  final String createdDate;

  const Staff({
    this.id,
    required this.name,
    this.phone,
    this.commission = 0,
    this.isActive = true,
    required this.createdDate,
  });

  /// Such as `10%` or `7.5%`.
  String get commissionLabel =>
      '${commission.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '')}%';

  factory Staff.fromMap(Map<String, dynamic> map) => Staff(
        id: map['id'] as int?,
        name: map['name'] as String,
        phone: map['phone'] as String?,
        commission: (map['commission'] as num? ?? 0).toDouble(),
        isActive: (map['is_active'] as int? ?? 1) == 1,
        createdDate: map['created_date'] as String,
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'phone': phone,
        'commission': commission,
        'is_active': isActive ? 1 : 0,
        'created_date': createdDate,
      };
}
