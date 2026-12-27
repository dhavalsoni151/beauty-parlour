import 'dart:io';

import 'package:beauty_parlour/core/database/database.dart';
import 'package:beauty_parlour/core/l10n/l10n.dart';
import 'package:beauty_parlour/core/models/appointment_models.dart';
import 'package:beauty_parlour/core/models/booking.dart';
import 'package:beauty_parlour/core/models/coupon.dart';
import 'package:beauty_parlour/core/models/customer_models.dart';
import 'package:beauty_parlour/core/models/recurring_expense.dart';
import 'package:beauty_parlour/core/models/visit_models.dart';
import 'package:beauty_parlour/core/models/waiting_entry.dart';
import 'package:beauty_parlour/core/providers/settings_provider.dart';
import 'package:beauty_parlour/core/theme/brand_colours.dart';
import 'package:beauty_parlour/core/utils/formatters.dart';
import 'package:beauty_parlour/core/models/photo.dart';
import 'package:beauty_parlour/core/models/product.dart';
import 'package:beauty_parlour/core/models/staff.dart';
import 'package:beauty_parlour/features/visits/bill_draft.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'bills.dart';
import 'new_visit.dart';
import 'test_database.dart';
import 'whole_app.dart';

const _screens = [
  '/',
  '/customers',
  '/reports',
  '/appointments',
  '/new-visit',
  '/new-visit?customerId=1',
  '/new-visit?editVisitId=1',
  '/visit/1',
  '/customer/1/profile',
  '/customer/1/edit',
  '/customer-groups',
  '/customer-group/1',
  '/customer/1/credit',
  '/customer/1/sell-package',
  '/prepaid',
  '/prepaid-package/3',
  '/voucher/new',
  '/voucher/7',
  '/search',
  '/pending-payments',
  '/appointment/new',
  '/appointment/1',
  '/appointment/1/edit',
  '/waiting-list',
  '/bridal-bookings',
  '/bridal-booking/new',
  '/bridal-booking/1',
  '/bridal-booking/1/edit',
  '/appointment/new?bookingId=1',
  '/reminders',
  '/lost-customers',
  '/campaigns',
  '/categories',
  '/service-types?categoryId=1',
  '/services',
  '/starter-services',
  '/packages',
  '/package/new',
  '/package/1/edit',
  '/coupons',
  '/staff',
  '/products',
  '/product/new',
  '/product/1',
  '/product/1/edit',
  '/service/1/products',
  '/expenses',
  '/expense/new',
  '/recurring-expenses',
  '/expense-categories',
  '/cash-closing',
  '/settings',
  '/parlour-details',
  '/branding',
  '/gst',
  '/backup-restore',
  '/import',
  '/pin-setup',
];

const _macFonts = {
  AppLanguage.hindi: '/System/Library/Fonts/Kohinoor.ttc',
  AppLanguage.gujarati: '/System/Library/Fonts/KohinoorGujarati.ttc',
};

/// The test font is twice as wide as the real one, so the real one is used. It
/// has no Hindi or Gujarati letters: those come from a font of the Mac.
Future<void> _loadFont(AppLanguage language) async {
  final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  final roboto = FontLoader('Roboto');
  for (final file in [
    ?_macFonts[language],
    if (language == AppLanguage.english)
      for (final weight in ['Regular', 'Medium', 'Bold']) '$fonts/Roboto-$weight.ttf',
  ]) {
    roboto.addFont(File(file).readAsBytes().then((b) => ByteData.sublistView(b)));
  }
  await roboto.load();
}

final _indian = RegExp('[\u0900-\u0963\u0966-\u097f\u0a80-\u0aff]');

/// The layout tests in [language]. Each language has a test file of its own,
/// because only the first font that a file loads is used.
void testEveryScreenIn(AppLanguage language) {
  useTestDatabase();
  tearDown(() => AppLanguage.english.use());
  for (final (name, size, scale) in [
    ('a small phone with text at 200%', const Size(320, 640), 2.0),
    ('a phone', const Size(360, 740), 1.0),
  ]) {
    testWidgets('every screen works in ${language.name} on $name', (tester) async {
      final problems = await problemsOnEveryScreen(tester, size, scale, language: language);
      expect(problems, isEmpty, reason: problems.join('\n'));
    }, skip: !File(_macFonts[language]!).existsSync());
  }
}

/// Something on every screen, with long names and large amounts.
Future<void> _addData() async {
  await addParlourData(package: true);
  await StaffDao().save(
    const Staff(
      name: 'Venkatanarasimharajuvaripeta Lakshmi',
      phone: '+91 90000 00002',
      commission: 12.5,
      createdDate: billDate,
    ),
  );
  final today = isoDate(DateTime.now());
  final long = await CustomerDao().insert(
    Customer(
      name: 'Venkatanarasimharajuvaripeta Lakshmi Subramaniam',
      phone: '+91 90000 00001',
      allergies: 'Ammonia, paraphenylenediamine and strong perfume',
      birthDate: '1990-${today.substring(5)}',
      notes: 'Prefers evenings',
      createdDate: billDate,
    ),
  );
  for (final id in [1, long]) {
    final visit = await addBill(customerId: id, total: 1234567, paid: 234567);
    await PhotoDao().giveConsent(id);
    for (final kind in [PhotoKind.before, PhotoKind.after]) {
      await PhotoDao().addToVisit(visit, kind, File('assets/images/logo.png'));
    }
    await addBill(customerId: id, total: 800, paid: 800, date: DateTime.now().toIso8601String());
    await AppointmentDao().insert(
      Appointment(
        customerId: id,
        serviceNameSnapshot: 'Hair colour, cut and blow dry',
        appointmentDate: today,
        startTime: '10:00',
        endTime: '11:30',
        createdDate: billDate,
      ),
    );
    await WaitingListDao().save(
      WaitingEntry(
        customerId: id,
        fromDate: today,
        toDate: today,
        notes: 'Only after five in the evening',
        createdDate: billDate,
        services: const {1: 'Cut'},
      ),
    );
  }
  for (final name in ['VIP', 'Brides of this wedding season', 'Family and friends']) {
    await CustomerGroupDao().setMember(await CustomerGroupDao().save(name), 1, true);
  }
  await PrepaidDao().addCredit(
    1,
    1234567,
    PaymentMethod.bankTransfer,
    note: 'Paid by her sister for the wedding',
  );
  await PrepaidDao().addAdvance(1, 234567, PaymentMethod.bankTransfer);
  for (final expiry in [today, '2025-01-01', '2099-01-01']) {
    await PrepaidDao().sellPackage(
      customerId: 1,
      serviceId: 2,
      serviceName: 'Hair colour, cut and blow dry',
      sessions: 100,
      price: 1234567,
      paid: 234567,
      expiryDate: expiry,
    );
  }
  final booking = await BookingDao().save(
    const Booking(
      customerId: 1,
      name: 'Wedding and reception in Hyderabad',
      notes: 'Six bridesmaids too',
      createdDate: billDate,
    ),
  );
  await PrepaidDao().addBookingMoney(booking, 1234567, PaymentMethod.bankTransfer);
  for (final status in [AppointmentStatus.pending, AppointmentStatus.notAttended]) {
    await AppointmentDao().insert(
      Appointment(
        customerId: 1,
        serviceNameSnapshot: 'Hair colour, cut and blow dry',
        appointmentDate: today,
        startTime: '06:00',
        status: status,
        bookingId: booking,
        eventName: 'Wedding day, before the ceremony',
        createdDate: billDate,
      ),
      services: const [
        AppointmentService(
          appointmentId: 0,
          serviceId: 2,
          categoryNameSnapshot: 'Hair',
          serviceNameSnapshot: 'Hair colour, cut and blow dry',
          price: 7654321,
          total: 7654321,
          staffId: 1,
        ),
      ],
    );
  }
  await PrepaidDao().sellVoucher(
    value: 1234567,
    expiryDate: '2099-01-01',
    method: PaymentMethod.bankTransfer,
    buyer: 'Venkatanarasimharajuvaripeta Lakshmi Subramaniam',
  );
  for (final (name, stock) in [
    ('Permanent hair colour without ammonia, dark brown, 200 ml', 12345),
    ('Shampoo', 1),
  ]) {
    await ProductDao().save(
      Product(name: name, cost: 12345, price: 54321, lowStock: 2, createdDate: billDate),
      openingStock: stock,
    );
  }
  final bill = BillDraft.edit((await VisitDao().get(1))!)..addProduct((await ProductDao().get(1))!);
  bill.setQuantity(bill.products.single, 123);
  bill.lines.first.staffId = 1;
  await VisitDao().updateVisit(
    bill.toVisit(customerId: 1, visitDate: billDate, createdDate: billDate),
    [for (final l in bill.lines) l.toVisitService(billDate)],
  );
  await ProductDao().changeStock(1, StockChangeType.damaged, -2, note: 'Broken on the way here');
  final category = await ExpenseDao().insertCategory(
    const ExpenseCategory(name: 'Electricity and water'),
  );
  final expense = await ExpenseDao().insert(
    Expense(
      expenseCategoryId: category,
      expenseDate: today,
      description: 'Bill for the whole building, with last month',
      amount: 123456.75,
      paymentMethod: PaymentMethod.bankTransfer,
      createdDate: billDate,
    ),
  );
  for (var i = 0; i < 4; i++) {
    await PhotoDao().addToExpense(expense, File('assets/images/logo.png'));
  }
  await RecurringExpenseDao().save(
    RecurringExpense(
      categoryId: category,
      description: 'Rent for the shop and the store room',
      amount: 45000,
      paymentMethod: PaymentMethod.cash,
      repeat: ExpenseRepeat.monthly,
      startDate: DateTime(2026),
      nextDate: DateTime(2026),
    ),
  );
  await CouponDao().save(
    Coupon(
      code: 'DIWALI2026',
      type: DiscountType.percent,
      value: 10,
      startDate: today,
      expiryDate: today,
      createdDate: billDate,
    ),
  );
}

/// Opens every screen and scrolls through it, and returns what is wrong. With
/// [contrastIn], it also measures how readable the text is with every
/// ready-made colour.
Future<List<String>> problemsOnEveryScreen(
  WidgetTester tester,
  Size size,
  double textScale, {
  ThemeMode? contrastIn,
  AppLanguage language = AppLanguage.english,
}) async {
  await tester.runAsync(() => _loadFont(language));
  await tester.runAsync(_addData);
  final settings = SettingsProvider();
  await tester.runAsync(() => settings.updateSetting('parlour_name', 'Glow Beauty Studio'));
  await tester.runAsync(settings.loadSettings);
  await tester.runAsync(() => settings.setLanguage(language));
  if (contrastIn != null) await tester.runAsync(() => settings.setThemeMode(contrastIn));
  final semantics = tester.ensureSemantics();

  final problems = <String>{};
  var screen = 'start';
  final report = FlutterError.onError;
  FlutterError.onError = (details) {
    final what = '${details.exception}'.split('\n').first;
    final where = RegExp(r'lib/[\w/]+\.dart:\d+').firstMatch('$details')?.group(0);
    problems.add('$screen: $what ($where)');
  };
  await openWholeApp(tester, settings);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = GoRouter.of(tester.element(find.byType(Scaffold).first));

  Future<void> check() async {
    // Words cut in two, except a name that is longer than the screen.
    for (final text in tester.renderObjectList<RenderParagraph>(find.byType(RichText))) {
      final words = text.text.toPlainText();
      if (text.softWrap &&
          text.maxLines == null &&
          text.overflow != TextOverflow.ellipsis && // the label of a field
          words.runes.first < 0xE000 && // not an icon
          !words.contains('Venkatanarasimha') &&
          // The Mac font has wider English letters and digits than a phone.
          (language == AppLanguage.english || words.contains(_indian)) &&
          text.getMinIntrinsicWidth(double.infinity) > text.size.width + 1) {
        problems.add(
          '$screen: a word is cut in "$words" (${text.size.width.round()} of '
          '${text.getMinIntrinsicWidth(double.infinity).round()})',
        );
      }
    }
    for (final guideline in [androidTapTargetGuideline, labeledTapTargetGuideline]) {
      final result = await guideline.evaluate(tester);
      if (!result.passed) problems.add('$screen: ${result.reason}');
    }
  }

  Future<void> checkContrast() async {
    for (final colour in BrandColour.values) {
      await tester.runAsync(
        () => settings.updateSetting('brand_primary', BrandColour.codeOf(Color(colour.value))),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      final result = await textContrastGuideline.evaluate(tester);
      if (!result.passed) problems.add('$screen in ${colour.label}: ${result.reason}');
    }
  }

  for (screen in _screens) {
    router.go('/');
    await tester.pump(const Duration(milliseconds: 400));
    if (screen != '/') router.push(screen).ignore();
    await settleApp(tester);
    await check();
    if (contrastIn != null) await checkContrast();
    final lists = find.byWidgetPredicate(
      (w) => w is Scrollable && axisDirectionToAxis(w.axisDirection) == Axis.vertical,
    );
    for (var i = 0; i < 12 && lists.evaluate().isNotEmpty; i++) {
      final position = tester.state<ScrollableState>(lists.last).position;
      if (position.pixels >= position.maxScrollExtent) break;
      position.jumpTo((position.pixels + size.height * 0.6).clamp(0, position.maxScrollExtent));
      await tester.pump(const Duration(milliseconds: 100));
      await check();
    }
  }
  FlutterError.onError = report;
  semantics.dispose();
  return problems.toList();
}
