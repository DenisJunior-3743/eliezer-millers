import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_colors.dart';

class AdminDrawer extends StatelessWidget {
  const AdminDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
              ),
              child: Column(
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.white,
                      border: Border.all(color: AppColors.primaryLight, width: 2),
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/icons/logo.png',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(Icons.business, color: AppColors.primary, size: 32);
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'ELIEZER MAIZE\nMILLERS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.white,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Admin Control',
                    style: TextStyle(color: AppColors.white.withAlpha(179), fontSize: 12),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  _sectionHeader('Dashboard'),
                  _item(context, Icons.dashboard, 'Dashboard', '/dashboard'),
                  const SizedBox(height: 8),

                  _sectionHeader('Factory'),
                  _item(context, Icons.grass, 'Raw Materials', '/factory/raw-material'),
                  _item(context, Icons.factory, 'Production', '/factory/production'),
                  _item(context, Icons.shopping_cart, 'Factory Sales', '/factory/sales'),
                  _item(context, Icons.send, 'Create Supply', '/factory/supply/create'),
                  _item(context, Icons.history, 'Supply History', '/factory/supply/history'),
                  const SizedBox(height: 8),

                  _sectionHeader('Outlet'),
                  _item(context, Icons.check_circle_outline, 'Confirm Supply', '/outlet/confirm-supply'),
                  _item(context, Icons.storefront, 'Outlet Sale', '/outlet/sale'),
                  _item(context, Icons.credit_card, 'Credit Sale', '/outlet/credit-sale'),
                  _item(context, Icons.payments, 'Credit Payment', '/outlet/credit-payment'),
                  _item(context, Icons.inventory, 'Stock View', '/outlet/stock'),
                  _item(context, Icons.card_giftcard, 'Free Grants', '/outlet/grant'),
                  const SizedBox(height: 8),

                  _sectionHeader('Management'),
                  _item(context, Icons.people, 'Employees', '/management/employees'),
                  _item(context, Icons.store, 'Outlets', '/management/outlets'),
                  _item(context, Icons.price_change, 'Prices', '/management/prices'),
                  _item(context, Icons.bar_chart, 'Reports', '/reports'),
                  _item(context, Icons.security, 'Audit Logs', '/management/audit'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: AppColors.grey500,
          letterSpacing: 0.6,
        ),
      ),
    );
  }

  Widget _item(BuildContext context, IconData icon, String label, String route) {
    return ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      onTap: () {
        Navigator.of(context).pop();
        context.go(route);
      },
      dense: true,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
  }
}
