import '../../core/database/database.dart';
import '../../core/l10n/l10n.dart';
import '../../core/models/appointment_models.dart';
import '../../core/models/coupon.dart';
import '../../core/models/customer_models.dart';
import '../../core/models/package_models.dart';
import '../../core/models/prepaid.dart';
import '../../core/models/product.dart';
import '../../core/models/visit_models.dart';
import '../../core/utils/bill_math.dart';

/// One service on a bill.
class BillLine {
  final Service service;
  double _price;
  int quantity;

  /// What a package session puts on the bill, while one pays for this line.
  /// [price] then can't be changed, and no discount applies to it.
  double? sessionPrice;

  /// Set when this line came with a package. [normalPrice] then keeps the
  /// service's own price, to show beside the package [price].
  final int? packageId;
  final double? normalPrice;

  /// Who did it, if chosen.
  int? get staffId => _staffId;
  int? _staffId;

  /// What its products cost when the saved bill was made.
  final double? _productCost;

  /// The GST rate of a line on a saved invoice.
  final double? _gstRate;

  /// The commission a saved bill agreed with that person.
  double? _commission;
  set staffId(int? id) {
    if (id == _staffId) return;
    _staffId = id;
    _commission = null;
  }

  BillLine({
    required this.service,
    required this._price,
    this.quantity = 1,
    this.packageId,
    this.normalPrice,
  }) : _productCost = null,
       _gstRate = null;

  BillLine._saved(VisitService s, {required this._price})
    : service = Service(
        id: s.serviceId,
        categoryId: s.categoryId ?? 0,
        serviceTypeId: s.serviceTypeId,
        name: s.serviceNameSnapshot,
        defaultPrice: s.price,
        createdDate: DateTime.now().toIso8601String(),
        categoryName: s.categoryNameSnapshot,
        serviceTypeName: s.serviceTypeNameSnapshot,
      ),
      quantity = s.quantity,
      _staffId = s.staffId,
      _commission = s.commission,
      _productCost = s.productCost,
      _gstRate = s.gstRate,
      packageId = s.isPackageItem ? s.packageId : null,
      normalPrice = s.isPackageItem ? (s.normalPriceSnapshot ?? s.price) : null;

  BillLine.fromJson(Map<String, dynamic> json)
    : service = Service.fromMap(json['service'] as Map<String, dynamic>),
      _price = (json['price'] as num).toDouble(),
      quantity = json['quantity'] as int,
      _staffId = json['staff_id'] as int?,
      _productCost = null,
      _gstRate = null,
      packageId = json['package_id'] as int?,
      normalPrice = (json['normal_price'] as num?)?.toDouble();

  Map<String, dynamic> toJson() => {
    'service': {
      ...service.toMap(),
      'category_name': service.categoryName,
      'service_type_name': service.serviceTypeName,
    },
    'price': _price,
    'quantity': quantity,
    'staff_id': staffId,
    'package_id': packageId,
    'normal_price': normalPrice,
  };

  double get price => sessionPrice ?? _price;
  set price(double value) => _price = value;
  bool get isSession => sessionPrice != null;
  bool get isPackageItem => packageId != null;
  double get total => price * quantity;

  VisitService toVisitService(String createdAt) => VisitService(
    visitId: 0,
    serviceId: service.id,
    // 0 stands for a category that no longer exists.
    categoryId: service.categoryId == 0 ? null : service.categoryId,
    serviceTypeId: service.serviceTypeId,
    serviceNameSnapshot: service.name,
    categoryNameSnapshot: service.categoryName ?? '',
    serviceTypeNameSnapshot: service.serviceTypeName,
    price: price,
    quantity: quantity,
    total: total,
    createdAt: createdAt,
    isPackageItem: isPackageItem,
    packageId: packageId,
    normalPriceSnapshot: normalPrice,
    staffId: staffId,
    commission: _commission,
    productCost: _productCost,
    gstRate: _gstRate,
  );
}

/// A product on a bill. Its price is that of the day it was put on the bill.
class BillProduct {
  final int id;
  final String name;
  final double price;
  final double cost;
  int quantity;

  /// How many the saved bill has, which are already out of the stock.
  final int taken;
  final double? _gstRate;

  BillProduct(Product product)
    : id = product.id!,
      name = product.name,
      price = product.price,
      cost = product.cost,
      quantity = 1,
      _gstRate = null,
      taken = 0;

  BillProduct._saved(VisitProduct p)
    : id = p.productId,
      name = p.name,
      price = p.price,
      cost = p.cost,
      quantity = p.quantity,
      _gstRate = p.gstRate,
      taken = p.quantity;

  BillProduct.fromJson(Map<String, dynamic> json)
    : id = json['product_id'] as int,
      name = json['product_name_snapshot'] as String,
      price = (json['price'] as num).toDouble(),
      cost = (json['cost'] as num).toDouble(),
      quantity = json['quantity'] as int,
      _gstRate = null,
      taken = 0;

  double get total => price * quantity;

  VisitProduct toVisitProduct() => VisitProduct(
    productId: id,
    name: name,
    price: price,
    cost: cost,
    quantity: quantity,
    gstRate: _gstRate,
  );
}

/// Money received for a new bill in one way.
class BillPayment {
  PaymentMethod method;
  double amount;
  BillPayment(this.method, [this.amount = 0]);
}

/// Prepaid money the customer has, and how much of it this bill uses.
class BillPrepaid {
  final Prepaid source;

  /// Whether the user wants it used. For a package that is so from the start.
  bool isUsed;
  double amount = 0;
  BillPrepaid(this.source, {this.isUsed = false});

  bool get isPackage => source.kind == PrepaidKind.package;
  bool get isVoucher => source.kind == PrepaidKind.voucher;
}

/// A bill while it is being made or edited, and the rules for its amounts.
/// It knows nothing about the screen or the database.
class BillDraft {
  /// The saved bill being edited, or null for a new one. Payments already on it
  /// are kept, so [paid] doesn't change and [payments] is empty.
  final Visit? editing;
  final List<BillLine> lines;
  final List<BillProduct> products;

  /// Only one package per bill. Its services are in [lines]; others can be added
  /// beside them.
  Package? package;
  DiscountType discountType = DiscountType.fixed;
  double discountValue = 0;

  /// Gives the discount while set, in place of one typed in.
  Coupon? coupon;

  /// The customer's loyalty reward and whether this bill uses it. On a saved
  /// bill it is what that bill already used.
  double rewardBalance = 0;
  bool useReward = false;

  /// The share of this bill that becomes a reward, or null for none.
  double? rewardPercent;

  /// How a new bill is paid, with each method at most once.
  final List<BillPayment> payments;

  /// What the customer paid earlier and can use now. It is set by [offer].
  List<BillPrepaid> prepaid = [];

  /// The prepaid money an unfinished bill used, and the packages it didn't,
  /// until they are offered again.
  Set<int> _wanted = {};
  Set<int> _refused = {};
  Set<int> _vouchers = {};

  /// Decides whether a package has expired.
  DateTime visitDate = DateTime.now();

  /// Received above the total, to keep as the customer's credit.
  double extra = 0;

  BillDraft()
    : editing = null,
      lines = [],
      products = [],
      payments = [BillPayment(PaymentMethod.cash)];

  BillDraft.edit(Visit visit)
    : editing = visit,
      lines = [
        for (final s in visit.services) BillLine._saved(s, price: s.price),
      ],
      products = [for (final p in visit.products) BillProduct._saved(p)],
      discountType = visit.discountType,
      discountValue = visit.discountValue,
      rewardBalance = visit.rewardUsed,
      useReward = visit.rewardUsed > 0,
      rewardPercent = visit.rewardPercent,
      payments = [] {
    for (final p in visit.payments.where(
      (p) => !p.isCancelled && p.prepaidServiceId != null,
    )) {
      lines
              .where((l) => l.service.id == p.prepaidServiceId && !l.isSession)
              .firstOrNull
              ?.sessionPrice =
          p.amount;
    }
    discountValue = limitDiscountValue(
      discountType,
      discountValue,
      discountable,
    );
    if (visit.couponId != null) {
      // As it was when the bill was saved. Only its discount matters here.
      applyCoupon(
        Coupon(
          id: visit.couponId,
          code: visit.couponCode ?? '',
          type: visit.discountType,
          value: visit.couponValue ?? visit.discountValue,
          startDate: '',
          expiryDate: '',
          createdDate: '',
        ),
      );
    }
    if (visit.hasPackage) {
      package = _savedPackage(
        visit.packageId,
        visit.packageNameSnapshot,
        visit.packagePrice,
        visit.createdDate,
      );
    }
  }

  /// A new bill for the [services] booked in [appointment].
  BillDraft.fromAppointment(
    Appointment appointment,
    List<VisitService> services,
  ) : editing = null,
      products = [],
      payments = [BillPayment(PaymentMethod.cash)],
      lines = [
        for (final s in services)
          BillLine._saved(
            s,
            price: s.isPackageItem ? s.price : s.price.roundToDouble(),
          ),
      ] {
    if (appointment.hasPackage) {
      package = _savedPackage(
        appointment.packageId,
        appointment.packageNameSnapshot,
        appointment.packagePrice,
        DateTime.now().toIso8601String(),
      );
    }
  }

  /// A new bill that was kept by [toJson].
  BillDraft.fromJson(Map<String, dynamic> json)
    : editing = null,
      lines = [
        for (final line in json['lines'] as List)
          BillLine.fromJson(line as Map<String, dynamic>),
      ],
      products = [
        for (final p in json['products'] as List? ?? const [])
          BillProduct.fromJson(p as Map<String, dynamic>),
      ],
      discountType = DiscountTypeX.fromString(json['discount_type'] as String),
      discountValue = (json['discount_value'] as num).toDouble(),
      coupon = switch (json['coupon']) {
        final Map<String, dynamic> coupon => Coupon.fromMap(coupon),
        _ => null,
      },
      payments = [
        for (final p in (json['payments'] as List).cast<Map<String, dynamic>>())
          BillPayment(
            PaymentMethodX.fromString(p['method'] as String),
            (p['amount'] as num).toDouble(),
          ),
      ],
      _wanted = {...?(json['prepaid'] as List?)?.cast<int>()},
      _refused = {...?(json['prepaid_off'] as List?)?.cast<int>()},
      _vouchers = {...?(json['vouchers'] as List?)?.cast<int>()},
      useReward = json['use_reward'] == true,
      keepPrices = json['keep_prices'] == true,
      extra = (json['extra'] as num? ?? 0).toDouble() {
    if (json['package'] case {
      'id': final int id,
      'name': final String name,
      'price': final num price,
    }) {
      package = _savedPackage(
        id,
        name,
        price.toDouble(),
        DateTime.now().toIso8601String(),
      );
    }
  }

  Map<String, dynamic> toJson() => {
    'lines': [for (final line in lines) line.toJson()],
    'products': [for (final p in products) p.toVisitProduct().toMap()],
    'package': package == null
        ? null
        : {
            'id': package!.id,
            'name': package!.name,
            'price': package!.packagePrice,
          },
    'discount_type': discountType.dbValue,
    'discount_value': discountValue,
    'coupon': coupon?.toMap(),
    'payments': [
      for (final p in payments)
        {'method': p.method.dbValue, 'amount': p.amount},
    ],
    'prepaid': [
      ..._wanted,
      for (final p in prepaid)
        if (p.isUsed) p.source.id!,
    ],
    'vouchers': [...voucherIds],
    'prepaid_off': [
      ..._refused,
      for (final p in prepaid)
        if (p.isPackage && !p.isUsed) p.source.id!,
    ],
    'use_reward': useReward,
    'keep_prices': keepPrices,
    'extra': extra,
  };

  /// The package as it was when the bill or appointment was saved, never as it
  /// is now, so later changes to it don't alter an old bill.
  Package _savedPackage(
    int? id,
    String? name,
    double? price,
    String createdDate,
  ) => Package(
    id: id,
    name: name ?? tr('Package'),
    packagePrice: price ?? 0,
    startDate: '',
    expiryDate: '',
    createdDate: createdDate,
    services: [
      for (final line in lines.where((l) => l.packageId == id))
        PackageService(
          packageId: id!,
          serviceId: line.service.id,
          categoryId: line.service.categoryId,
          serviceTypeId: line.service.serviceTypeId,
          categoryNameSnapshot: line.service.categoryName ?? '',
          serviceTypeNameSnapshot: line.service.serviceTypeName,
          serviceNameSnapshot: line.service.name,
          normalPrice: line.normalPrice ?? line.price,
          packageServiceAmount: line.price,
          quantity: line.quantity,
        ),
    ],
  );

  bool get isEditing => editing != null;

  // ─── Services ─────────────────────────────────────────────────

  BillLine? lineFor(Service service) =>
      lines.where((l) => l.service.id == service.id).firstOrNull;

  /// The customer's special prices, by service. See [useCustomPrices].
  Map<int, int> customPrices = const {};

  /// What [service] costs this customer, in whole rupees.
  double priceOf(Service service) =>
      customPrices[service.id]?.toDouble() ??
      service.defaultPrice.roundToDouble();

  /// Goes over to the special [prices] of the customer. Services on the bill
  /// follow, unless their price was typed or agreed. Package services keep
  /// their bundle price.
  void useCustomPrices(Map<int, int> prices) {
    final automatic = [
      for (final line in lines)
        if (!line.isPackageItem && line._price == priceOf(line.service)) line,
    ];
    customPrices = prices;
    keepPrices = false; // it was ticked for the customer before
    for (final line in automatic) {
      line.price = priceOf(line.service);
    }
  }

  /// Whether the prices were agreed for this bill only, as for the events of a
  /// bridal booking. They are then not offered to be kept.
  bool arePricesAgreed = false;

  /// Whether to keep [typedPrices] for the customer's next bills.
  bool keepPrices = false;

  /// The services whose price was typed on this new bill.
  List<BillLine> get typedPrices => [
    if (!isEditing && !arePricesAgreed)
      for (final line in lines)
        if (!line.isPackageItem &&
            !line.isSession &&
            line.service.id != null &&
            line.price > 0 &&
            line.price != priceOf(line.service))
          line,
  ];

  /// Adds [service], or removes it (see [remove]).
  void toggle(Service service) {
    final line = lineFor(service);
    line == null
        ? lines.add(BillLine(service: service, price: priceOf(service)))
        : remove(line);
  }

  /// Removes [line], or the whole package when it came with one.
  void remove(BillLine line) {
    line.isPackageItem ? removePackage() : lines.remove(line);
    limitPayments();
  }

  bool get isEmpty => lines.isEmpty && products.isEmpty;

  /// Such as `1 service, 2 products`.
  String get servicesLabel {
    final sold = products.fold(0, (sum, p) => sum + p.quantity);
    return [
      if (lines.isNotEmpty || sold == 0)
        lines.length == 1
            ? tr('1 service')
            : tr('{lines} services', {'lines': lines.length}),
      if (sold > 0)
        sold == 1 ? tr('1 product') : tr('{sold} products', {'sold': sold}),
    ].join(', ');
  }

  /// Adds one of [product].
  void addProduct(Product product) {
    final found = products.where((p) => p.id == product.id).firstOrNull;
    found == null ? products.add(BillProduct(product)) : found.quantity++;
  }

  /// Sets how many there are. With none, the product is removed.
  void setQuantity(BillProduct product, int quantity) {
    quantity > 0 ? product.quantity = quantity : products.remove(product);
    limitPayments();
  }

  /// Adds the services of an earlier visit at today's prices. Its discount,
  /// package and payments are not copied; services that came with a package are
  /// added on their own. Returns the names of those not in [offered], which are
  /// left out.
  List<String> repeat(Visit last, List<Service> offered) {
    final missing = <String>[];
    for (final old in last.services) {
      final service = offered.where((s) => s.id == old.serviceId).firstOrNull;
      if (service == null) {
        missing.add(old.serviceNameSnapshot);
      } else if (lineFor(service) == null) {
        lines.add(
          BillLine(
            service: service,
            price: priceOf(service),
            quantity: old.quantity,
          ),
        );
      }
    }
    return missing;
  }

  void removePackage() {
    lines.removeWhere((l) => l.isPackageItem);
    package = null;
  }

  /// Puts [chosen] and its services on the bill, in place of any other package.
  void applyPackage(Package chosen) {
    removePackage();
    package = chosen;
    for (final s in chosen.services) {
      lines.add(
        BillLine(
          service: Service(
            id: s.serviceId,
            categoryId: s.categoryId ?? 0,
            serviceTypeId: s.serviceTypeId,
            name: s.serviceNameSnapshot,
            defaultPrice: s.normalPrice,
            createdDate: DateTime.now().toIso8601String(),
            categoryName: s.categoryNameSnapshot,
            serviceTypeName: s.serviceTypeNameSnapshot,
          ),
          price: s.packageServiceAmount,
          quantity: s.quantity,
          packageId: chosen.id,
          normalPrice: s.normalPrice,
        ),
      );
    }
  }

  /// What the services of [package] normally cost, and what this bill charges.
  ({double normal, double charged, double discount}) packageAmounts(
    Package package,
  ) {
    final charged = lines
        .where((l) => l.packageId == package.id)
        .fold(0.0, (sum, l) => sum + l.total);
    return (
      normal: package.normalTotal,
      charged: charged,
      discount: package.normalTotal - charged,
    );
  }

  // ─── Amounts ──────────────────────────────────────────────────

  double get servicesTotal => lines.fold(0, (sum, l) => sum + l.total);
  double get productsTotal => products.fold(0, (sum, p) => sum + p.total);
  double get subtotal => servicesTotal + productsTotal;

  double get _sessions =>
      lines.fold(0, (sum, l) => sum + (l.isSession ? l.total : 0));

  /// The part of [subtotal] a discount applies to. Package sessions were given
  /// their price when the package was sold.
  double get discountable => subtotal - _sessions;

  /// The reward comes off after the discount, and never off package sessions.
  ({double discount, double reward, double total}) get _totals {
    final wanted = useReward ? rewardBalance : 0.0;
    final rest = billTotals(
      subtotal: discountable,
      type: discountType,
      value: discountValue,
      alreadyPaid: isEditing ? paid - _sessions + wanted : 0,
    );
    final reward = wanted.clamp(0.0, rest.total);
    return (
      discount: rest.discount,
      reward: reward,
      total: rest.total - reward + _sessions,
    );
  }

  double get discountAmount => _totals.discount;
  double get rewardUsed => _totals.reward;

  /// What this bill adds to the reward once it is paid.
  double get rewardEarned => rewardFor(total, rewardPercent);
  double get total => _totals.total;
  double get paid => editing?.totalPaid ?? _received + prepaidUsed;
  double get _received => payments.fold(0, (sum, p) => sum + p.amount);
  double get prepaidUsed => prepaid.fold(0, (sum, p) => sum + p.amount);

  /// The money that changes hands now.
  double get receivedNow => _received + extra;
  double get pending => (total - paid).clamp(0, double.infinity);

  PaymentStatus get status {
    if (paid >= total) return PaymentStatus.paid;
    return paid > 0 ? PaymentStatus.partiallyPaid : PaymentStatus.pending;
  }

  void applyCoupon(Coupon chosen) {
    coupon = chosen;
    discountType = chosen.type;
    discountValue = chosen.value;
  }

  void removeCoupon() {
    coupon = null;
    discountValue = 0;
  }

  void setDiscountType(DiscountType type) {
    discountType = type;
    discountValue = 0;
  }

  void setDiscount(double value) =>
      discountValue = limitDiscountValue(discountType, value, discountable);

  // ─── Payments ─────────────────────────────────────────────────

  /// The most [payment] can be, given the others.
  double limitFor(BillPayment payment) =>
      (total - paid + payment.amount).clamp(0, double.infinity);

  void setPaid(BillPayment payment, double value) =>
      payment.amount = value.clamp(0.0, limitFor(payment));

  /// Offers what the customer paid earlier, in place of anyone else's. With
  /// [useAdvance], an advance for this appointment is used from the start. A
  /// session is always used when its service is on the bill, unless [useSessions]
  /// is false because the prices were agreed.
  void offer(
    List<Prepaid> usable, {
    bool useAdvance = false,
    bool useSessions = true,
  }) {
    prepaid = [
      // Vouchers go first, because other money doesn't expire.
      for (final p in [
        ...usable.where((p) => p.kind == PrepaidKind.voucher),
        ...usable.where((p) => p.kind != PrepaidKind.voucher),
      ])
        BillPrepaid(
          p,
          isUsed: p.kind == PrepaidKind.package
              ? useSessions && !_refused.contains(p.id)
              : _wanted.contains(p.id) ||
                    (useAdvance &&
                        (p.kind == PrepaidKind.advance ||
                            p.kind == PrepaidKind.booking)),
        ),
    ];
    _wanted = {};
    _refused = {};
    _vouchers = {};
    limitPayments();
  }

  /// The vouchers on this bill. An unfinished bill needs them offered again.
  Set<int> get voucherIds => {
    ..._vouchers,
    for (final p in prepaid)
      if (p.isVoucher) p.source.id!,
  };

  /// Adds a voucher that was found by its code. It is used before other money,
  /// which doesn't expire.
  void addVoucher(Prepaid voucher) {
    prepaid
      ..removeWhere((p) => p.source.id == voucher.id)
      ..insert(0, BillPrepaid(voucher, isUsed: true));
    limitPayments();
  }

  void usePrepaid(BillPrepaid source, bool use) {
    source.isUsed = use;
    limitPayments();
  }

  /// The packages for [service], the first to expire first.
  Iterable<BillPrepaid> packagesFor(Service service) =>
      prepaid.where((p) => p.isPackage && p.source.serviceId == service.id);

  /// Why a package or voucher can't be used on this bill, or null if it can.
  String? problemWith(BillPrepaid prepaid) =>
      prepaid.source.problemOn(visitDate.toIso8601String());

  /// Puts one session on each line that a package covers.
  void _useSessions() {
    for (final line in lines) {
      line.sessionPrice = null;
    }
    for (final p in prepaid.where((p) => p.isPackage)) {
      p.amount = 0;
      if (!p.isUsed || problemWith(p) != null) continue;
      final line = lines
          .where(
            (l) =>
                l.service.id == p.source.serviceId &&
                !l.isSession &&
                !l.isPackageItem &&
                l.quantity == 1,
          )
          .firstOrNull;
      if (line == null) continue;
      p.amount = line.sessionPrice = p.source.sessionValue;
    }
  }

  /// Lowers what was entered once the bill has become smaller than that. The
  /// prepaid money goes first, as far as the bill and what is left of it allow.
  void limitPayments() {
    if (isEditing) return;
    _useSessions();
    var left = discountable - discountAmount - rewardUsed;
    for (final p in prepaid.where((p) => !p.isPackage)) {
      p.amount = p.isUsed && problemWith(p) == null
          ? p.source.balance.clamp(0.0, left)
          : 0;
      left -= p.amount;
    }
    for (final p in payments) {
      p.amount = p.amount.clamp(0.0, left);
      left -= p.amount;
    }
    if (!canKeepExtra) extra = 0;
  }

  /// The methods [payment] can use: those no other payment has.
  List<PaymentMethod> methodsFor(BillPayment payment) => [
    for (final m in PaymentMethodX.all)
      if (!payments.any((p) => p != payment && p.method == m)) m,
  ];

  /// Whether the customer may have handed over more than the bill.
  bool get canKeepExtra => !isEditing && _received > 0 && pending == 0;

  /// The credit to add with a new bill, in the method paid with last.
  BillExtra? get extraToSave => canKeepExtra && extra > 0
      ? (amount: extra, method: payments.lastWhere((p) => p.amount > 0).method)
      : null;

  bool get canSplit =>
      !isEditing &&
      _received > 0 &&
      pending > 0 &&
      payments.length < PaymentMethodX.all.length;

  /// Adds a payment for the rest of the bill, in a method not used yet.
  void split() => payments.add(
    BillPayment(
      PaymentMethodX.all.firstWhere((m) => !payments.any((p) => p.method == m)),
    ),
  );

  // ─── Saving ───────────────────────────────────────────────────

  /// The payments to save with a new bill. Like [toVisit], they are limited to
  /// the total, so together they always match its paid amount.
  List<Payment> toPayments(String paymentDate) {
    final saved = <Payment>[];
    var left = total;
    for (final p in prepaid) {
      final amount = p.amount.clamp(0.0, left);
      left -= amount;
      if (amount > 0) {
        saved.add(
          Payment(
            visitId: 0,
            paymentDate: paymentDate,
            amount: amount,
            paymentMethod: PaymentMethod.prepaid,
            prepaidId: p.source.id,
          ),
        );
      }
    }
    for (final p in payments) {
      final amount = p.amount.clamp(0.0, left);
      left -= amount;
      if (amount > 0) {
        saved.add(
          Payment(
            visitId: 0,
            paymentDate: paymentDate,
            amount: amount,
            paymentMethod: p.method,
          ),
        );
      }
    }
    return saved;
  }

  /// The bill to save. [validPackage] is [package] as checked just before
  /// saving. The bill may have become smaller since the discount or payment was
  /// entered, so both are limited again.
  Visit toVisit({
    required int customerId,
    required String visitDate,
    required String createdDate,
    Package? validPackage,
  }) {
    final amounts = validPackage == null ? null : packageAmounts(validPackage);
    return Visit(
      id: editing?.id,
      customerId: customerId,
      visitDate: visitDate,
      subtotal: subtotal,
      discountType: discountType,
      discountValue: limitDiscountValue(
        discountType,
        discountValue,
        discountable,
      ),
      discountAmount: discountAmount,
      finalTotal: total,
      totalPaid: paid.clamp(0.0, total),
      pendingAmount: pending,
      paymentStatus: status,
      notes: editing?.notes,
      createdDate: createdDate,
      packageId: package?.id,
      packageNameSnapshot: validPackage?.name,
      packageNormalTotal: amounts?.normal,
      packagePrice: amounts?.charged,
      packageDiscount: amounts?.discount,
      couponId: coupon?.id,
      couponCode: coupon?.code,
      couponValue: coupon?.value,
      rewardUsed: rewardUsed,
      products: [for (final p in products) p.toVisitProduct()],
    );
  }
}
