import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../models/user_model.dart';
import '../blocs/auth/auth_bloc.dart';
import '../constants/app_constants.dart';
import '../../modules/auth/splash_screen.dart';
import '../../modules/auth/login_screen.dart';
import '../../modules/auth/forgot_password_screen.dart';
import '../../modules/auth/sign_up_screen.dart';
import '../../modules/dashboard/dashboard_screen.dart';
import '../../modules/factory/raw_material_screen.dart';
import '../../modules/factory/production_screen.dart';
import '../../modules/factory/factory_sales_screen.dart';
import '../../modules/factory/supply_create_screen.dart';
import '../../modules/factory/supply_history_screen.dart';
import '../../modules/outlet/confirm_supply_screen.dart';
import '../../modules/outlet/outlet_sale_screen.dart';
import '../../modules/outlet/credit_payment_screen.dart';
import '../../modules/outlet/outlet_stock_screen.dart';
import '../../modules/management/employee_management_screen.dart';
import '../../modules/management/outlet_management_screen.dart';
import '../../modules/management/price_management_screen.dart';
import '../../modules/management/audit_log_screen.dart';
import '../../modules/reports/reports_screen.dart';
import '../../modules/shared/notifications_screen.dart';
import '../../modules/shared/profile_screen.dart';

class AppRouter {
  static GoRouter router(AuthBloc authBloc) {
    return GoRouter(
      initialLocation: '/splash',
      refreshListenable: GoRouterRefreshStream(authBloc.stream),
      redirect: (context, state) {
        final authState = authBloc.state;
        final location = state.matchedLocation;

        // Stay on splash while the splash screen plays its own animation and
        // then navigates programmatically via context.go().
        if (location == '/splash') return null;

        // If not authenticated, redirect to login (except on auth screens)
        if (authState is AuthUnauthenticated) {
          if (location != '/login' &&
              location != '/forgot-password' &&
              location != '/signup') {
            return '/login';
          }
        }

        // If authenticated, redirect away from auth-only screens
        if (authState is AuthAuthenticated) {
          final user = authState.user;
          if (location == '/login' ||
              location == '/forgot-password' ||
              location == '/signup') {
            return _defaultRouteFor(user);
          }

          if (!_isRouteAllowedForUser(location, user)) {
            return _defaultRouteFor(user);
          }
        }

        return null;
      },
      routes: [
        GoRoute(path: '/splash', builder: (_, __) => const SplashScreen()),
        GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
        GoRoute(path: '/forgot-password', builder: (_, __) => const ForgotPasswordScreen()),
        GoRoute(path: '/signup', builder: (_, __) => const SignUpScreen()),
        GoRoute(path: '/dashboard', builder: (_, __) => const DashboardScreen()),
        GoRoute(path: '/profile', builder: (_, __) => const ProfileScreen()),
        GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
        // Factory
        GoRoute(path: '/factory/raw-material', builder: (_, __) => const RawMaterialScreen()),
        GoRoute(path: '/factory/production', builder: (_, __) => const ProductionScreen()),
        GoRoute(path: '/factory/sales', builder: (_, __) => const FactorySalesScreen()),
        GoRoute(path: '/factory/sale', builder: (_, __) => const OutletSaleScreen()),
        GoRoute(path: '/factory/credit-payment', builder: (_, __) => const CreditPaymentScreen()),
        GoRoute(
          path: '/factory/stock',
          builder: (_, __) => const OutletStockScreen(
            locationType: AppConstants.locationFactory,
            useCurrentOutletId: false,
            screenTitle: 'Factory Stock',
          ),
        ),
        GoRoute(path: '/factory/supply/create', builder: (_, __) => const SupplyCreateScreen()),
        GoRoute(path: '/factory/supply/history', builder: (_, __) => const SupplyHistoryScreen()),
        // Outlet
        GoRoute(path: '/outlet/confirm-supply', builder: (_, __) => const ConfirmSupplyScreen()),
        GoRoute(path: '/outlet/sale', builder: (_, __) => const OutletSaleScreen()),
        GoRoute(path: '/outlet/credit-sale', builder: (_, __) => const OutletSaleScreen(initialMode: OutletSaleMode.credit)),
        GoRoute(path: '/outlet/credit-payment', builder: (_, __) => const CreditPaymentScreen()),
        GoRoute(path: '/outlet/stock', builder: (_, __) => const OutletStockScreen()),
        GoRoute(path: '/outlet/grant', builder: (_, __) => const OutletSaleScreen(initialMode: OutletSaleMode.grant)),
        // Management
        GoRoute(path: '/management/employees', builder: (_, __) => const EmployeeManagementScreen()),
        GoRoute(path: '/management/outlets', builder: (_, __) => const OutletManagementScreen()),
        GoRoute(path: '/management/prices', builder: (_, __) => const PriceManagementScreen()),
        GoRoute(path: '/management/audit', builder: (_, __) => const AuditLogScreen()),
        // Reports
        GoRoute(path: '/reports', builder: (_, __) => const ReportsScreen()),
      ],
    );
  }
}

// Helper to refresh router on BLoC state change
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream stream) {
    stream.listen((_) => notifyListeners());
  }
}

String _defaultRouteFor(UserModel user) {
  if (user.isFactory) return '/dashboard';
  return '/dashboard';
}

bool _isRouteAllowedForUser(String location, UserModel user) {
  if (user.isManagerOrAdmin) {
    return true;
  }

  if (user.isFactory) {
    return location == '/dashboard' ||
        location == '/profile' ||
        location == '/notifications' ||
        location.startsWith('/factory/');
  }

  if (user.isOutlet) {
    return location == '/dashboard' ||
        location == '/profile' ||
        location == '/notifications' ||
        location.startsWith('/outlet/');
  }

  return false;
}