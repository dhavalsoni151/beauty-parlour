import '../l10n/l10n.dart';
import 'gst.dart';
import 'prepaid.dart';

enum PaymentStatus { paid, partiallyPaid, pending, writtenOff, cancelled }

extension PaymentStatusX on PaymentStatus {
  String get label {
    switch (this) {
      case PaymentStatus.paid: return tr('Paid');
      case PaymentStatus.partiallyPaid: return tr('Partly paid');
      case PaymentStatus.pending: return tr('Not paid');
      case PaymentStatus.writtenOff: return tr('Written off');
      case PaymentStatus.cancelled: return tr('Cancelled');
    }
  }

  /// Status of a bill whose balance has not been written off.
  static PaymentStatus fromAmounts(double totalPaid, double pending) {
    if (pending <= 0) return PaymentStatus.paid;
    if (totalPaid > 0) return PaymentStatus.partiallyPaid;
    return PaymentStatus.pending;
  }

  static PaymentStatus fromString(String s) {
    switch (s.toUpperCase()) {
      case 'PAID': return PaymentStatus.paid;
      case 'PARTIALLY_PAID': return PaymentStatus.partiallyPaid;
      case 'WRITTEN_OFF': return PaymentStatus.writtenOff;
      case 'CANCELLED': return PaymentStatus.cancelled;
      default: return PaymentStatus.pending;
    }
  }

  String get dbValue {
    switch (this) {
      case PaymentStatus.paid: return 'PAID';
      case PaymentStatus.partiallyPaid: return 'PARTIALLY_PAID';
      case PaymentStatus.pending: return 'PENDING';
      case PaymentStatus.writtenOff: return 'WRITTEN_OFF';
      case PaymentStatus.cancelled: return 'CANCELLED';
    }
  }
}

enum DiscountType { fixed, percent }

extension DiscountTypeX on DiscountType {
  String get dbValue => this == DiscountType.fixed ? 'FIXED' : 'PERCENT';
  static DiscountType fromString(String s) =>
      s.toUpperCase() == 'PERCENT' ? DiscountType.percent : DiscountType.fixed;
}

enum PaymentMethod {
  cash,
  upi,
  card,
  bankTransfer,
  other,

  /// From money received earlier (see `Prepaid`). Never offered as a choice.
  prepaid,
}

extension PaymentMethodX on PaymentMethod {
  String get label {
    switch (this) {
      case PaymentMethod.cash: return tr('Cash');
      case PaymentMethod.upi: return 'UPI';
      case PaymentMethod.card: return tr('Card');
      case PaymentMethod.bankTransfer: return tr('Bank Transfer');
      case PaymentMethod.other: return tr('Other');
      case PaymentMethod.prepaid: return tr('Paid in advance');
    }
  }

  String get dbValue {
    switch (this) {
      case PaymentMethod.cash: return 'CASH';
      case PaymentMethod.upi: return 'UPI';
      case PaymentMethod.card: return 'CARD';
      case PaymentMethod.bankTransfer: return 'BANK_TRANSFER';
      case PaymentMethod.other: return 'OTHER';
      case PaymentMethod.prepaid: return 'PREPAID';
    }
  }

  static PaymentMethod fromString(String s) {
    switch (s.toUpperCase()) {
      case 'UPI': return PaymentMethod.upi;
      case 'CARD': return PaymentMethod.card;
      case 'BANK_TRANSFER': return PaymentMethod.bankTransfer;
      case 'OTHER': return PaymentMethod.other;
      case 'PREPAID': return PaymentMethod.prepaid;
      default: return PaymentMethod.cash;
    }
  }

  /// The ways to receive money.
  static List<PaymentMethod> get all =>
      [PaymentMethod.cash, PaymentMethod.upi, PaymentMethod.card, PaymentMethod.bankTransfer, PaymentMethod.other];
}

class VisitService {
  final int? id;
  final int visitId;
  final int? serviceId; // nullable — service master row may be gone/optional
  final int? categoryId;
  final int? serviceTypeId;
  final String categoryNameSnapshot;
  final String? serviceTypeNameSnapshot;
  final String serviceNameSnapshot;
  final double price; // unit price actually charged (package amount if part of a package)
  final int quantity;
  final double total;
  final String? createdAt;

  /// True if this line was added as part of a package (see [Package]). The
  /// amount charged is already reflected in [price]/[total] so existing
  /// revenue aggregates keep working unmodified; this flag and
  /// [normalPriceSnapshot] are only consumed by package-aware reports.
  final bool isPackageItem;
  final int? packageId;

  /// The service's own normal/default price at the time it was billed.
  /// Null for regular (non-package) lines, where [price] already is the
  /// normal price.
  final double? normalPriceSnapshot;

  /// Who did it, if chosen, and the commission in percent agreed at that time.
  /// Without a commission, saving the bill takes the person's current one.
  final int? staffId;
  final String? staffName;
  final double? commission;

  /// What the products used for one cost when it was billed. Null on bills older
  /// than this figure; without it, saving the bill works it out.
  final double? productCost;

  /// The GST in [price], in percent; null when the bill isn't a GST invoice.
  final double? gstRate;

  const VisitService({
    this.id,
    required this.visitId,
    this.serviceId,
    this.categoryId,
    this.serviceTypeId,
    required this.categoryNameSnapshot,
    this.serviceTypeNameSnapshot,
    required this.serviceNameSnapshot,
    required this.price,
    this.quantity = 1,
    required this.total,
    this.createdAt,
    this.isPackageItem = false,
    this.packageId,
    this.normalPriceSnapshot,
    this.staffId,
    this.staffName,
    this.commission,
    this.productCost,
    this.gstRate,
  });

  factory VisitService.fromMap(Map<String, dynamic> map) {
    return VisitService(
      id: map['id'] as int?,
      visitId: map['visit_id'] as int,
      serviceId: map['service_id'] as int?,
      categoryId: map['category_id'] as int?,
      serviceTypeId: map['service_type_id'] as int?,
      categoryNameSnapshot: map['category_name_snapshot'] as String? ?? '',
      serviceTypeNameSnapshot: map['service_type_name_snapshot'] as String?,
      serviceNameSnapshot: map['service_name_snapshot'] as String,
      price: (map['price'] as num).toDouble(),
      quantity: map['quantity'] as int? ?? 1,
      total: (map['total'] as num).toDouble(),
      createdAt: map['created_at'] as String?,
      isPackageItem: (map['is_package_item'] as int? ?? 0) == 1,
      packageId: map['package_id'] as int?,
      normalPriceSnapshot: (map['normal_price_snapshot'] as num?)?.toDouble(),
      staffId: map['staff_id'] as int?,
      staffName: map['staff_name'] as String?,
      commission: (map['commission'] as num?)?.toDouble(),
      productCost: (map['product_cost'] as num?)?.toDouble(),
      gstRate: (map['gst_rate'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'visit_id': visitId,
      'service_id': serviceId,
      'category_id': categoryId,
      'service_type_id': serviceTypeId,
      'category_name_snapshot': categoryNameSnapshot,
      'service_type_name_snapshot': serviceTypeNameSnapshot,
      'service_name_snapshot': serviceNameSnapshot,
      'price': price,
      'quantity': quantity,
      'total': total,
      'created_at': createdAt,
      'is_package_item': isPackageItem ? 1 : 0,
      'package_id': packageId,
      'normal_price_snapshot': normalPriceSnapshot,
      'staff_id': staffId,
      'commission': commission,
      'product_cost': productCost,
    };
  }

  /// "Category → ServiceType → Service" path derived purely from snapshot
  /// fields (never live joins) so historical bills never change.
  String get pathLabel {
    final parts = <String>[
      if (categoryNameSnapshot.isNotEmpty) categoryNameSnapshot,
      if (serviceTypeNameSnapshot != null && serviceTypeNameSnapshot!.isNotEmpty)
        serviceTypeNameSnapshot!,
      serviceNameSnapshot,
    ];
    return parts.join(' → ');
  }
}

/// A product sold on a bill, with its name and prices as they were then.
class VisitProduct {
  final int productId;
  final String name;

  /// What the customer pays and what the parlour paid, for one.
  final double price;
  final double cost;
  final int quantity;

  /// The GST in [price], in percent; null when the bill isn't a GST invoice.
  final double? gstRate;

  const VisitProduct({
    required this.productId,
    required this.name,
    required this.price,
    required this.cost,
    this.quantity = 1,
    this.gstRate,
  });

  double get total => price * quantity;

  VisitProduct.fromMap(Map<String, dynamic> map)
      : productId = map['product_id'] as int,
        name = map['product_name_snapshot'] as String,
        price = (map['price'] as num).toDouble(),
        cost = (map['cost'] as num).toDouble(),
        gstRate = (map['gst_rate'] as num?)?.toDouble(),
        quantity = map['quantity'] as int;

  Map<String, dynamic> toMap() => {
        'product_id': productId,
        'product_name_snapshot': name,
        'price': price,
        'cost': cost,
        'quantity': quantity,
        'total': total,
      };
}

class Visit {
  final int? id;
  final int customerId;
  final String visitDate;
  final double subtotal;
  final DiscountType discountType;
  final double discountValue;
  final double discountAmount;
  final double finalTotal;
  final double totalPaid;
  final double pendingAmount;
  final PaymentStatus paymentStatus;
  final String? notes;
  final String createdDate;

  /// Package snapshot (null when no package was used on this visit). Once
  /// set, these values are frozen — later edits to the package master never
  /// change them (see `PackageDao`/`packages` table).
  final int? packageId;
  final String? packageNameSnapshot;
  final double? packageNormalTotal;
  final double? packagePrice;
  final double? packageDiscount;

  /// The coupon that gave the discount, as it was then; null without one.
  /// [couponValue] can be more than [discountValue], which is limited to the bill.
  final int? couponId;
  final String? couponCode;
  final double? couponValue;

  /// The loyalty reward taken off this bill, after the discount.
  final double rewardUsed;

  /// What this bill earns the customer once it is paid, at the percentage it was
  /// saved with. Worked out by `RewardDao` when the bill is saved.
  final double rewardEarned;
  final double? rewardPercent;

  /// The invoice number and the parlour's GSTIN then. Null when this isn't a
  /// GST invoice. Set by `GstDao` when the bill is first saved.
  final String? invoiceNumber;
  final String? gstNumber;

  /// Set only by `VisitDao.cancelVisit`; null while the visit counts.
  final String? cancelledDate;
  final String? cancelReason;

  // Joined fields
  String? customerName;
  String? customerPhone;
  List<VisitService> services;
  List<VisitProduct> products;
  List<Payment> payments;

  Visit({
    this.id,
    required this.customerId,
    required this.visitDate,
    required this.subtotal,
    required this.discountType,
    required this.discountValue,
    required this.discountAmount,
    required this.finalTotal,
    required this.totalPaid,
    required this.pendingAmount,
    required this.paymentStatus,
    this.notes,
    required this.createdDate,
    this.packageId,
    this.packageNameSnapshot,
    this.packageNormalTotal,
    this.packagePrice,
    this.packageDiscount,
    this.couponId,
    this.couponCode,
    this.couponValue,
    this.rewardUsed = 0,
    this.rewardEarned = 0,
    this.rewardPercent,
    this.invoiceNumber,
    this.gstNumber,
    this.cancelledDate,
    this.cancelReason,
    this.customerName,
    this.customerPhone,
    this.services = const [],
    this.products = const [],
    this.payments = const [],
  });

  bool get hasPackage => packageId != null;
  bool get isInvoice => invoiceNumber != null;

  /// The GST inside [finalTotal], for each rate. Empty when this isn't a GST
  /// invoice. Needs [services] and [products].
  List<GstPart> get gst => !isInvoice
      ? const []
      : gstParts([
          for (final s in services) (s.gstRate ?? 0, s.total),
          for (final p in products) (p.gstRate ?? 0, p.total),
        ], finalTotal);
  double get gstTotal => gst.fold(0, (sum, p) => sum + p.tax);
  bool get isCancelled => paymentStatus == PaymentStatus.cancelled;

  factory Visit.fromMap(Map<String, dynamic> map) {
    return Visit(
      id: map['id'] as int?,
      customerId: map['customer_id'] as int,
      visitDate: map['visit_date'] as String,
      subtotal: (map['subtotal'] as num).toDouble(),
      discountType: DiscountTypeX.fromString(map['discount_type'] as String? ?? 'FIXED'),
      discountValue: (map['discount_value'] as num? ?? 0).toDouble(),
      discountAmount: (map['discount_amount'] as num? ?? 0).toDouble(),
      finalTotal: (map['final_total'] as num).toDouble(),
      totalPaid: (map['total_paid'] as num? ?? 0).toDouble(),
      pendingAmount: (map['pending_amount'] as num? ?? 0).toDouble(),
      paymentStatus: PaymentStatusX.fromString(map['payment_status'] as String? ?? 'PENDING'),
      notes: map['notes'] as String?,
      createdDate: map['created_date'] as String,
      packageId: map['package_id'] as int?,
      packageNameSnapshot: map['package_name_snapshot'] as String?,
      packageNormalTotal: (map['package_normal_total'] as num?)?.toDouble(),
      packagePrice: (map['package_price'] as num?)?.toDouble(),
      packageDiscount: (map['package_discount'] as num?)?.toDouble(),
      couponId: map['coupon_id'] as int?,
      couponCode: map['coupon_code'] as String?,
      couponValue: (map['coupon_value'] as num?)?.toDouble(),
      rewardUsed: (map['reward_used'] as num? ?? 0).toDouble(),
      rewardEarned: (map['reward_earned'] as num? ?? 0).toDouble(),
      rewardPercent: (map['reward_percent'] as num?)?.toDouble(),
      invoiceNumber: map['invoice_number'] as String?,
      gstNumber: map['gst_number'] as String?,
      cancelledDate: map['cancelled_date'] as String?,
      cancelReason: map['cancel_reason'] as String?,
      customerName: map['customer_name'] as String?,
      customerPhone: map['customer_phone'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'customer_id': customerId,
      'visit_date': visitDate,
      'subtotal': subtotal,
      'discount_type': discountType.dbValue,
      'discount_value': discountValue,
      'discount_amount': discountAmount,
      'final_total': finalTotal,
      'total_paid': totalPaid,
      'pending_amount': pendingAmount,
      'payment_status': paymentStatus.dbValue,
      'notes': notes,
      'created_date': createdDate,
      'package_id': packageId,
      'package_name_snapshot': packageNameSnapshot,
      'package_normal_total': packageNormalTotal,
      'package_price': packagePrice,
      'package_discount': packageDiscount,
      'coupon_id': couponId,
      'coupon_code': couponCode,
      'coupon_value': couponValue,
      'reward_used': rewardUsed,
    };
  }

  Visit copyWith({
    int? id,
    double? totalPaid,
    double? pendingAmount,
    PaymentStatus? paymentStatus,
    List<Payment>? payments,
  }) {
    return Visit(
      id: id ?? this.id,
      customerId: customerId,
      visitDate: visitDate,
      subtotal: subtotal,
      discountType: discountType,
      discountValue: discountValue,
      discountAmount: discountAmount,
      finalTotal: finalTotal,
      totalPaid: totalPaid ?? this.totalPaid,
      pendingAmount: pendingAmount ?? this.pendingAmount,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      notes: notes,
      createdDate: createdDate,
      packageId: packageId,
      packageNameSnapshot: packageNameSnapshot,
      packageNormalTotal: packageNormalTotal,
      packagePrice: packagePrice,
      packageDiscount: packageDiscount,
      couponId: couponId,
      couponCode: couponCode,
      couponValue: couponValue,
      rewardUsed: rewardUsed,
      rewardEarned: rewardEarned,
      rewardPercent: rewardPercent,
      invoiceNumber: invoiceNumber,
      gstNumber: gstNumber,
      cancelledDate: cancelledDate,
      cancelReason: cancelReason,
      customerName: customerName,
      customerPhone: customerPhone,
      services: services,
      products: products,
      payments: payments ?? this.payments,
    );
  }
}

class Payment {
  final int? id;
  final int visitId;
  final String paymentDate;
  final double amount;
  final PaymentMethod paymentMethod;
  final String? notes;

  /// The prepaid money it came from, and what that is. It was already counted
  /// as collected when it was received.
  final int? prepaidId;
  final PrepaidKind? prepaidKind;

  /// The service whose session paid it, when it came from a package.
  final int? prepaidServiceId;

  /// Set only by `PaymentDao.cancel` and `correct`; null while it counts.
  final String? cancelledDate;
  final String? cancelReason;

  const Payment({
    this.id,
    required this.visitId,
    required this.paymentDate,
    required this.amount,
    required this.paymentMethod,
    this.notes,
    this.prepaidId,
    this.prepaidKind,
    this.prepaidServiceId,
    this.cancelledDate,
    this.cancelReason,
  });

  bool get isCancelled => cancelledDate != null;
  bool get isPrepaid => prepaidId != null;
  String get label => prepaidKind?.label ?? paymentMethod.label;

  factory Payment.fromMap(Map<String, dynamic> map) {
    return Payment(
      id: map['id'] as int?,
      visitId: map['visit_id'] as int,
      paymentDate: map['payment_date'] as String,
      amount: (map['amount'] as num).toDouble(),
      paymentMethod: PaymentMethodX.fromString(map['payment_method'] as String? ?? 'CASH'),
      notes: map['notes'] as String?,
      prepaidId: map['prepaid_id'] as int?,
      prepaidKind: switch (map['prepaid_kind']) {
        final String kind => PrepaidKind.fromString(kind),
        _ => null,
      },
      prepaidServiceId: map['prepaid_service_id'] as int?,
      cancelledDate: map['cancelled_date'] as String?,
      cancelReason: map['cancel_reason'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'visit_id': visitId,
      'payment_date': paymentDate,
      'amount': amount,
      'payment_method': paymentMethod.dbValue,
      'notes': notes,
      'prepaid_id': prepaidId,
    };
  }
}

class WriteOff {
  final int? id;
  final int visitId;
  final double amount;
  final String writeOffDate;
  final String reason;
  final String? notes;

  /// When this write-off was reversed; null while it still applies.
  final String? reversedDate;

  const WriteOff({
    this.id,
    required this.visitId,
    required this.amount,
    required this.writeOffDate,
    required this.reason,
    this.notes,
    this.reversedDate,
  });

  factory WriteOff.fromMap(Map<String, dynamic> map) {
    return WriteOff(
      id: map['id'] as int?,
      visitId: map['visit_id'] as int,
      amount: (map['amount'] as num).toDouble(),
      writeOffDate: map['write_off_date'] as String,
      reason: map['reason'] as String? ?? '',
      notes: map['notes'] as String?,
      reversedDate: map['reversed_date'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'visit_id': visitId,
      'amount': amount,
      'write_off_date': writeOffDate,
      'reason': reason,
      'notes': notes,
      'reversed_date': reversedDate,
    };
  }
}

class ExpenseCategory {
  final int? id;
  final String name;
  final bool isActive;

  const ExpenseCategory({
    this.id,
    required this.name,
    this.isActive = true,
  });

  factory ExpenseCategory.fromMap(Map<String, dynamic> map) {
    return ExpenseCategory(
      id: map['id'] as int?,
      name: map['name'] as String,
      isActive: (map['is_active'] as int? ?? 1) == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'is_active': isActive ? 1 : 0,
    };
  }
}

class Expense {
  final int? id;
  final int expenseCategoryId;
  final String expenseDate;
  final String description;
  final double amount;
  final PaymentMethod paymentMethod;
  final String? notes;
  final String createdDate;
  String? categoryName;

  /// How many photos of its bill are kept.
  final int photoCount;

  Expense({
    this.id,
    required this.expenseCategoryId,
    required this.expenseDate,
    required this.description,
    required this.amount,
    required this.paymentMethod,
    this.notes,
    required this.createdDate,
    this.categoryName,
    this.photoCount = 0,
  });

  factory Expense.fromMap(Map<String, dynamic> map) {
    return Expense(
      id: map['id'] as int?,
      expenseCategoryId: map['expense_category_id'] as int,
      expenseDate: map['expense_date'] as String,
      description: map['description'] as String,
      amount: (map['amount'] as num).toDouble(),
      paymentMethod: PaymentMethodX.fromString(map['payment_method'] as String? ?? 'CASH'),
      notes: map['notes'] as String?,
      createdDate: map['created_date'] as String,
      categoryName: map['category_name'] as String?,
      photoCount: map['photo_count'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'expense_category_id': expenseCategoryId,
      'expense_date': expenseDate,
      'description': description,
      'amount': amount,
      'payment_method': paymentMethod.dbValue,
      'notes': notes,
      'created_date': createdDate,
    };
  }

  Expense copyWith({
    int? id,
    int? expenseCategoryId,
    String? expenseDate,
    String? description,
    double? amount,
    PaymentMethod? paymentMethod,
    String? notes,
    String? createdDate,
    String? categoryName,
  }) {
    return Expense(
      id: id ?? this.id,
      expenseCategoryId: expenseCategoryId ?? this.expenseCategoryId,
      expenseDate: expenseDate ?? this.expenseDate,
      description: description ?? this.description,
      amount: amount ?? this.amount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      notes: notes ?? this.notes,
      createdDate: createdDate ?? this.createdDate,
      categoryName: categoryName ?? this.categoryName,
    );
  }
}
