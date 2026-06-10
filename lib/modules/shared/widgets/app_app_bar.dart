import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../core/blocs/auth/auth_bloc.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/blocs/theme/theme_cubit.dart';
import '../../../core/theme/app_colors.dart';
import 'dialog_layout.dart';

class AppAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool showBack;
  final bool showMenu;
  final List<Widget>? extraActions;
  final VoidCallback? onBackPressed;
  final VoidCallback? onMenuPressed;
  final Widget? leading;

  const AppAppBar({
    super.key,
    required this.title,
    this.showBack = false,
    this.showMenu = false,
    this.extraActions,
    this.onBackPressed,
    this.onMenuPressed,
    this.leading,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    void defaultBackAction() {
      if (GoRouter.of(context).canPop()) {
        context.pop();
        return;
      }

      final location = GoRouterState.of(context).matchedLocation;
      if (location == '/signup' || location == '/forgot-password') {
        context.go('/login');
        return;
      }

      context.go('/dashboard');
    }

    return AppBar(
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
      leading: leading ??
          (showBack
              ? IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: onBackPressed ?? defaultBackAction,
                )
              : (showMenu
                  ? IconButton(
                      icon: const Icon(Icons.menu),
                      onPressed: onMenuPressed,
                    )
                  : null)),
      actions: [
        ...?extraActions,
        // Theme toggle
        BlocBuilder<ThemeCubit, bool>(
          builder: (context, isDark) => IconButton(
            icon: Icon(isDark ? Icons.light_mode : Icons.dark_mode),
            onPressed: () => context.read<ThemeCubit>().toggle(),
            tooltip: isDark ? 'Light Mode' : 'Dark Mode',
          ),
        ),
        // Notifications
        StreamBuilder<int>(
          stream: NotificationService().watchUnreadCount(),
          initialData: 0,
          builder: (context, snapshot) {
            final unread = snapshot.data ?? 0;
            return IconButton(
              onPressed: () => context.push('/notifications'),
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.notifications_outlined),
                  if (unread > 0)
                    Positioned(
                      right: -2,
                      top: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.error,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        constraints: const BoxConstraints(minWidth: 16, minHeight: 14),
                        child: Text(
                          unread > 99 ? '99+' : unread.toString(),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        // Profile
        IconButton(
          icon: const Icon(Icons.account_circle_outlined),
          onPressed: () => context.push('/profile'),
        ),
        // Logout
        IconButton(
          icon: const Icon(Icons.logout),
          tooltip: 'Sign Out',
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (_) => AlertDialog(
                insetPadding: kWideDialogInsetPadding,
                title: const Text('Sign Out'),
                content: dialogWideContent(
                  context,
                  const Text('Are you sure you want to sign out?'),
                  maxWidth: 560,
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                  TextButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Sign Out', style: TextStyle(color: AppColors.error)),
                  ),
                ],
              ),
            );
            if (confirm == true && context.mounted) {
              context.read<AuthBloc>().add(AuthLogoutRequested());
            }
          },
        ),
      ],
    );
  }
}