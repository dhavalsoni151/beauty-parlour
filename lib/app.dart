import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'core/l10n/l10n.dart';
import 'core/theme/app_theme.dart';
import 'core/providers/settings_provider.dart';
import 'core/providers/app_lock_provider.dart';
import 'core/services/demo_mode.dart';
import 'core/services/notification_service.dart';
import 'features/security/pin_lock_screen.dart';
import 'features/security/pin_setup_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'features/customers/customers_list_screen.dart';
import 'features/customers/customer_form_screen.dart';
import 'features/customers/customer_groups_screen.dart';
import 'features/customers/credit_screen.dart';
import 'features/customers/customer_profile_screen.dart';
import 'features/customers/custom_prices_screen.dart';
import 'features/services/categories_screen.dart';
import 'features/services/services_screen.dart';
import 'features/services/service_types_screen.dart';
import 'features/visits/new_visit_screen.dart';
import 'features/visits/visit_detail_screen.dart';
import 'features/payments/pending_payments_screen.dart';
import 'features/cash_closing/cash_closing_screen.dart';
import 'features/expenses/expenses_screen.dart';
import 'features/expenses/recurring_expenses_screen.dart';
import 'features/expenses/expense_form_screen.dart';
import 'features/expenses/expense_categories_screen.dart';
import 'features/reports/reports_home_screen.dart';
import 'features/search/search_screen.dart';
import 'features/appointments/appointments_screen.dart';
import 'features/appointments/waiting_list_screen.dart';
import 'features/bookings/booking_form_screen.dart';
import 'features/bookings/booking_screen.dart';
import 'features/bookings/bookings_screen.dart';
import 'features/appointments/appointment_form_screen.dart';
import 'features/campaigns/campaigns_screen.dart';
import 'features/coupons/coupons_screen.dart';
import 'features/packages/packages_screen.dart';
import 'features/packages/package_form_screen.dart';
import 'features/prepaid/package_sale_screen.dart';
import 'features/prepaid/prepaid_screen.dart';
import 'features/prepaid/sell_package_screen.dart';
import 'features/prepaid/sell_voucher_screen.dart';
import 'features/prepaid/voucher_screen.dart';
import 'features/products/product_form_screen.dart';
import 'features/products/product_screen.dart';
import 'features/products/products_screen.dart';
import 'features/products/service_products_screen.dart';
import 'features/staff/staff_screen.dart';
import 'features/reminders/lost_customers_screen.dart';
import 'features/reminders/reminders_screen.dart';
import 'features/settings/branding_screen.dart';
import 'features/settings/gst_screen.dart';
import 'features/settings/design_preview_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/settings/parlour_details_screen.dart';
import 'features/settings/backup_restore_screen.dart';
import 'shared/widgets/main_scaffold.dart';
import 'features/import/import_screen.dart';
import 'features/services/starter_services_screen.dart';
import 'features/setup/setup_screen.dart';
import 'features/splash/splash_screen.dart';
import 'shared/widgets/demo_bar.dart';
import 'shared/widgets/design.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter _router = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/splash',
  routes: [
    ShellRoute(
      navigatorKey: _shellNavigatorKey,
      builder: (context, state, child) => MainScaffold(child: child),
      routes: [
        GoRoute(
          path: '/',
          builder: (c, s) => const PageWidth(DashboardScreen()),
        ),
        GoRoute(
          path: '/customers',
          builder: (c, s) => const CustomersListScreen(),
        ),
        GoRoute(
          path: '/reports',
          builder: (c, s) => const PageWidth(ReportsHomeScreen()),
        ),
        GoRoute(
          path: '/appointments',
          builder: (c, s) => const AppointmentsScreen(),
        ),
      ],
    ),
    // Full-screen splash (no bottom nav). Shown once per cold start, then
    // replaced by the dashboard.
    GoRoute(
      path: '/splash',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const SplashScreen(),
    ),
    GoRoute(
      path: '/setup',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(SetupScreen()),
    ),
    // Full-screen routes (no bottom nav)
    GoRoute(
      path: '/new-visit',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) {
        final customerId = s.uri.queryParameters['customerId'];
        final fromAppointmentId = s.uri.queryParameters['fromAppointmentId'];
        final editVisitId = s.uri.queryParameters['editVisitId'];
        return PageWidth(
          NewVisitScreen(
            preselectedCustomerId: customerId != null
                ? int.tryParse(customerId)
                : null,
            fromAppointmentId: fromAppointmentId != null
                ? int.tryParse(fromAppointmentId)
                : null,
            editVisitId: editVisitId != null ? int.tryParse(editVisitId) : null,
            repeatLastVisit: s.uri.queryParameters['repeat'] == 'true',
            continueUnfinished: s.uri.queryParameters['continue'] == 'true',
          ),
        );
      },
    ),
    GoRoute(
      path: '/reminders',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(RemindersScreen()),
    ),
    GoRoute(
      path: '/lost-customers',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(LostCustomersScreen()),
    ),
    GoRoute(
      path: '/appointment/new',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) {
        final customerId = s.uri.queryParameters['customerId'];
        // Minutes after midnight.
        final time = int.tryParse(s.uri.queryParameters['time'] ?? '');
        return PageWidth(
          AppointmentFormScreen(
            preselectedCustomerId: customerId != null
                ? int.tryParse(customerId)
                : null,
            bookingId: int.tryParse(s.uri.queryParameters['bookingId'] ?? ''),
            waitingId: int.tryParse(s.uri.queryParameters['waitingId'] ?? ''),
            initialDate: DateTime.tryParse(s.uri.queryParameters['date'] ?? ''),
            initialTime: time == null
                ? null
                : TimeOfDay(hour: time ~/ 60, minute: time % 60),
          ),
        );
      },
    ),
    GoRoute(
      path: '/bridal-bookings',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(BookingsScreen()),
    ),
    GoRoute(
      path: '/bridal-booking/new',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        BookingFormScreen(
          customerId: int.tryParse(s.uri.queryParameters['customerId'] ?? ''),
        ),
      ),
    ),
    GoRoute(
      path: '/bridal-booking/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) =>
          PageWidth(BookingScreen(id: int.parse(s.pathParameters['id']!))),
    ),
    GoRoute(
      path: '/bridal-booking/:id/edit',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        BookingFormScreen(bookingId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/appointment/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        AppointmentScreen(appointmentId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/appointment/:id/edit',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        AppointmentFormScreen(
          appointmentId: int.parse(s.pathParameters['id']!),
        ),
      ),
    ),
    GoRoute(
      path: '/customer/new',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(CustomerFormScreen()),
    ),
    GoRoute(
      path: '/customer-groups',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(CustomerGroupsScreen()),
    ),
    GoRoute(
      path: '/customer-group/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        GroupMembersScreen(groupId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/customer-group/:id/prices',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        CustomPricesScreen.group(int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/customer/:id/edit',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        CustomerFormScreen(customerId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/customer/:id/profile',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        CustomerProfileScreen(customerId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/customer/:id/prices',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        CustomPricesScreen.customer(int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/customer/:id/credit',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        CreditScreen(customerId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/customer/:id/sell-package',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        SellPackageScreen(customerId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/prepaid',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(PrepaidScreen()),
    ),
    GoRoute(
      path: '/voucher/new',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        SellVoucherScreen(
          customerId: int.tryParse(s.uri.queryParameters['customerId'] ?? ''),
        ),
      ),
    ),
    GoRoute(
      path: '/voucher/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) =>
          PageWidth(VoucherScreen(id: int.parse(s.pathParameters['id']!))),
    ),
    GoRoute(
      path: '/prepaid-package/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) =>
          PageWidth(PackageSaleScreen(id: int.parse(s.pathParameters['id']!))),
    ),
    GoRoute(
      path: '/search',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(SearchScreen()),
    ),
    GoRoute(
      path: '/categories',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(CategoriesScreen()),
    ),
    GoRoute(
      path: '/starter-services',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(StarterServicesScreen()),
    ),
    GoRoute(
      path: '/services',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) {
        final categoryId = s.uri.queryParameters['categoryId'];
        return PageWidth(
          ServicesScreen(
            initialCategoryId: categoryId != null
                ? int.tryParse(categoryId)
                : null,
          ),
        );
      },
    ),
    GoRoute(
      path: '/service-types',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) {
        final categoryId = int.tryParse(
          s.uri.queryParameters['categoryId'] ?? '',
        );
        return PageWidth(ServiceTypesScreen(categoryId: categoryId ?? 0));
      },
    ),
    GoRoute(
      path: '/visit/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        VisitDetailScreen(visitId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/pending-payments',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(PendingPaymentsScreen()),
    ),
    GoRoute(
      path: '/campaigns',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(CampaignsScreen()),
    ),
    GoRoute(
      path: '/products',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(ProductsScreen()),
    ),
    GoRoute(
      path: '/product/new',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(ProductFormScreen()),
    ),
    GoRoute(
      path: '/product/:id',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) =>
          PageWidth(ProductScreen(id: int.parse(s.pathParameters['id']!))),
    ),
    GoRoute(
      path: '/product/:id/edit',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) =>
          PageWidth(ProductFormScreen(id: int.parse(s.pathParameters['id']!))),
    ),
    GoRoute(
      path: '/service/:id/products',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        ServiceProductsScreen(serviceId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/staff',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(StaffScreen()),
    ),
    GoRoute(
      path: '/coupons',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(CouponsScreen()),
    ),
    GoRoute(
      path: '/waiting-list',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(WaitingListScreen()),
    ),
    GoRoute(
      path: '/cash-closing',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(CashClosingScreen()),
    ),
    GoRoute(
      path: '/expenses',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(ExpensesScreen()),
    ),
    GoRoute(
      path: '/expense/new',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(ExpenseFormScreen()),
    ),
    GoRoute(
      path: '/expense/:id/edit',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        ExpenseFormScreen(expenseId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/recurring-expenses',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(RecurringExpensesScreen()),
    ),
    GoRoute(
      path: '/expense-categories',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(ExpenseCategoriesScreen()),
    ),
    GoRoute(
      path: '/settings',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(SettingsScreen()),
    ),
    GoRoute(
      path: '/parlour-details',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(ParlourDetailsScreen()),
    ),
    GoRoute(
      path: '/gst',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(GstScreen()),
    ),
    GoRoute(
      path: '/branding',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(BrandingScreen()),
    ),
    if (kDebugMode)
      GoRoute(
        path: '/design-preview',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (c, s) => const PageWidth(DesignPreviewScreen()),
      ),
    GoRoute(
      path: '/import',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(ImportScreen()),
    ),
    GoRoute(
      path: '/backup-restore',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        demoMode.value ? const NoBackupInDemo() : const BackupRestoreScreen(),
      ),
    ),
    GoRoute(
      path: '/packages',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(PackagesScreen()),
    ),
    GoRoute(
      path: '/package/new',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(PackageFormScreen()),
    ),
    GoRoute(
      path: '/package/:id/edit',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => PageWidth(
        PackageFormScreen(packageId: int.parse(s.pathParameters['id']!)),
      ),
    ),
    GoRoute(
      path: '/pin-setup',
      parentNavigatorKey: _rootNavigatorKey,
      builder: (c, s) => const PageWidth(PinSetupScreen()),
    ),
  ],
);

class BeautyParlourApp extends StatelessWidget {
  const BeautyParlourApp({super.key});

  @override
  Widget build(BuildContext context) {
    final brand = Color(
      context.select((SettingsProvider s) => s.brand.primary),
    );
    return MaterialApp.router(
      title: context.select((SettingsProvider s) => s.parlourName),
      theme: AppTheme.of(brand),
      darkTheme: AppTheme.of(brand, Brightness.dark),
      themeMode: context.select((SettingsProvider s) => s.themeMode),
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.systemBars(Theme.of(context).brightness),
        child: _AppLockGate(
          child: DemoFrame(
            onLeave: () => showDemo(_router, false),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

/// Wraps the whole app (via [MaterialApp.builder]) and shows [PinLockScreen]
/// on top of everything whenever a PIN is configured and the session is
/// currently locked (cold start, or resumed from the background).
class _AppLockGate extends StatefulWidget {
  final Widget child;
  const _AppLockGate({required this.child});

  @override
  State<_AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<_AppLockGate>
    with WidgetsBindingObserver {
  final _tapped = NotificationService.instance.tappedAppointment;
  late final SettingsProvider _settings = context.read<SettingsProvider>();
  late final AppLockProvider _appLock = context.read<AppLockProvider>();
  late final Listenable _openWhenReady = Listenable.merge([
    _tapped,
    _settings,
    _appLock,
    _router.routerDelegate,
  ]);

  /// Text isn't looked up through a [BuildContext], so after another language is
  /// chosen everything that is open is built again.
  void _redraw() {
    void mark(Element element) {
      element.markNeedsBuild();
      element.visitChildren(mark);
    }

    (context as Element).visitChildren(mark);
  }

  bool get _showLock => _settings.isPinEnabled && _appLock.isLocked;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openWhenReady.addListener(_openTappedAppointment);
    AppLanguage.changes.addListener(_redraw);
  }

  /// Opens the appointment whose notification was tapped. It waits for the
  /// PIN, and for the splash screen, which would replace it.
  void _openTappedAppointment() {
    final id = _tapped.value;
    // It belongs to the parlour's own records, so it waits for the demo to end.
    if (id == null || !_settings.isLoaded || _showLock || demoMode.value)
      return;
    final route = _router.routerDelegate.currentConfiguration;
    if (route.isEmpty || route.last.matchedLocation == '/splash') return;
    _tapped.value = null;
    // Not opened twice when it is already on top.
    if (route.last.matchedLocation != '/appointment/$id') {
      _router.push('/appointment/$id');
    }
  }

  @override
  void dispose() {
    _openWhenReady.removeListener(_openTappedAppointment);
    AppLanguage.changes.removeListener(_redraw);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back leaves the app while it is locked, instead of closing the screen
  /// behind the lock.
  @override
  Future<bool> didPopRoute() async {
    if (!_showLock) return false;
    unawaited(SystemNavigator.pop());
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-lock whenever the app leaves the foreground so the PIN is required
    // again every time the app is (re)opened, per the product requirement.
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      context.read<AppLockProvider>().lock();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<SettingsProvider, AppLockProvider>(
      builder: (context, settings, appLock, _) {
        if (!settings.isLoaded) {
          return Material(
            color: context.colors.background,
            child: const Center(child: CircularProgressIndicator()),
          );
        }
        return Stack(
          children: [
            // The lock only covers what is behind it, so that is also closed to
            // screen readers and the keyboard. It stays open, unsaved text and all.
            ExcludeSemantics(
              excluding: _showLock,
              child: ExcludeFocus(excluding: _showLock, child: widget.child),
            ),
            if (_showLock) const PinLockScreen(),
          ],
        );
      },
    );
  }
}
