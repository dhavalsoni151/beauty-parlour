import '../l10n/l10n.dart';
import '../utils/formatters.dart';

/// What the contents of a pack are measured in.
enum ProductUnit {
  ml('ml'),
  g('g'),
  pieces('pieces');

  const ProductUnit(this._label);
  final String _label;
  String get label => tr(_label);
}

/// Something the parlour sells or uses, counted in whole packs.
class Product {
  final int? id;
  final String name;

  /// What the parlour pays for one, and what a customer pays.
  final double cost;
  final double price;

  /// The app warns when this many or fewer are left. Zero warns when none are.
  final int lowStock;
  final bool isActive;

  /// How much is in one, such as 500 [unit]. Null when only whole packs matter.
  final double? packSize;
  final ProductUnit unit;

  /// The GST in its price, in percent. Null for the parlour's usual rate.
  final double? gstRate;
  final String createdDate;

  /// Worked out from its stock changes by the database. It can be below zero
  /// when more was sold than was entered.
  final int stock;

  const Product({
    this.id,
    required this.name,
    this.cost = 0,
    this.price = 0,
    this.lowStock = 0,
    this.isActive = true,
    this.packSize,
    this.unit = ProductUnit.ml,
    this.gstRate,
    required this.createdDate,
    this.stock = 0,
  });

  bool get isLow => isActive && stock <= lowStock;

  /// What [amount] of it costs, in [unit]s or, without a pack size, in packs.
  double costOf(double amount) => cost * amount / (packSize ?? 1);

  /// Such as `20 ml`.
  String amountLabel(double amount) => packSize != null
      ? '${plainNumber(amount)} ${unit.label}'
      : amount == 1
          ? tr('1 pack')
          : tr('{amount} packs', {'amount': plainNumber(amount)});

  /// Such as `5 left`.
  String get stockLabel => switch (stock) {
        0 => tr('None left'),
        < 0 => tr('{stock} missing', {'stock': -stock}),
        _ => tr('{stock} left', {'stock': stock}),
      };

  factory Product.fromMap(Map<String, dynamic> map) => Product(
        id: map['id'] as int?,
        name: map['name'] as String,
        cost: (map['cost'] as num? ?? 0).toDouble(),
        price: (map['price'] as num? ?? 0).toDouble(),
        lowStock: map['low_stock'] as int? ?? 0,
        isActive: (map['is_active'] as int? ?? 1) == 1,
        packSize: (map['pack_size'] as num?)?.toDouble(),
        unit: ProductUnit.values.firstWhere((u) => u.name == map['unit'],
            orElse: () => ProductUnit.ml),
        gstRate: (map['gst_rate'] as num?)?.toDouble(),
        createdDate: map['created_date'] as String,
        stock: (map['stock'] as num? ?? 0).toInt(),
      );

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'cost': cost,
        'price': price,
        'low_stock': lowStock,
        'is_active': isActive ? 1 : 0,
        'pack_size': packSize,
        'unit': packSize == null ? null : unit.name,
        'gst_rate': gstRate,
        'created_date': createdDate,
      };
}

enum StockChangeType {
  opening('Stock at the start'),
  bought('Bought'),
  used('Used in the parlour'),
  damaged('Damaged or expired'),
  sold('Sold'),
  returned('Back from a bill'),
  counted('Counted again');

  const StockChangeType(this._label);
  final String _label;
  String get label => tr(_label);

  static StockChangeType fromString(String s) =>
      values.firstWhere((t) => t.name == s, orElse: () => counted);
}

/// Packs that came in (above zero) or went out (below zero).
class StockChange {
  final int id;
  final StockChangeType type;
  final int quantity;
  final String? note;
  final String date;

  /// The bill it was sold on.
  final int? visitId;

  /// What was left after it.
  final int left;

  StockChange.fromMap(Map<String, dynamic> map)
      : id = map['id'] as int,
        type = StockChangeType.fromString(map['type'] as String),
        quantity = map['quantity'] as int,
        note = map['note'] as String?,
        date = map['change_date'] as String,
        visitId = map['visit_id'] as int?,
        left = (map['stock_left'] as num).toInt();

  String get day => AppFormatters.formatDate(DateTime.parse(date));
}
