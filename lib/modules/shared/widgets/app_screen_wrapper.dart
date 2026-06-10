import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/blocs/auth/auth_bloc.dart';
import 'app_app_bar.dart';
import 'admin_drawer.dart';
import 'screen_header_section.dart';

class AppScreenWrapper extends StatelessWidget {
  final String title;
  final Widget body;
  final bool showHeaderSection;
  final bool showBack;
  final bool enableScroll;
  final bool enableDrawer;
  final VoidCallback? onBackPressed;
  final List<Widget>? extraActions;
  final RefreshCallback? onRefresh;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final EdgeInsetsGeometry fixedBodyPadding;

  const AppScreenWrapper({
    super.key,
    required this.title,
    required this.body,
    this.showHeaderSection = true,
    this.showBack = false,
    this.enableScroll = true,
    this.enableDrawer = true,
    this.onBackPressed,
    this.extraActions,
    this.onRefresh,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.fixedBodyPadding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    final scaffoldKey = GlobalKey<ScaffoldState>();
    final authState = context.read<AuthBloc>().state;
    final user = authState is AuthAuthenticated ? authState.user : null;
    final userName = (user != null && user.fullName.isNotEmpty)
        ? user.fullName
        : (user?.firstName ?? 'User');
    final showDrawer = enableDrawer && (user?.isManagerOrAdmin ?? false);

    return Scaffold(
      key: scaffoldKey,
      appBar: AppAppBar(
        title: title,
        showBack: showBack,
        leading: (!showBack && showDrawer)
            ? IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => scaffoldKey.currentState?.openDrawer(),
              )
            : null,
        onBackPressed: onBackPressed,
        extraActions: extraActions,
      ),
      drawer: showDrawer ? const AdminDrawer() : null,
      floatingActionButton: floatingActionButton,
      floatingActionButtonLocation: floatingActionButtonLocation,
      body: enableScroll
          ? _buildScrollableBody(userName, user != null)
          : _buildFixedBody(userName, user != null),
    );
  }

  Widget _buildScrollableBody(String userName, bool isAuthenticated) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeaderSection)
          ScreenHeaderSection(
            userName: userName,
            isAuthenticated: isAuthenticated,
          ),
        if (onRefresh != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.blueGrey.withAlpha(16),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              children: [
                Icon(Icons.swipe_down_alt, size: 18, color: Colors.blueGrey),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Swipe down to refresh this screen.',
                    style: TextStyle(color: Colors.blueGrey),
                  ),
                ),
              ],
            ),
          ),
        ],
        body,
      ],
    );

    final scrollView = SingleChildScrollView(
      physics: onRefresh != null
          ? const AlwaysScrollableScrollPhysics()
          : const ClampingScrollPhysics(),
      padding: const EdgeInsets.all(16),
      child: content,
    );

    if (onRefresh != null) {
      return RefreshIndicator(
        onRefresh: onRefresh!,
        child: scrollView,
      );
    }

    return scrollView;
  }

  Widget _buildFixedBody(String userName, bool isAuthenticated) {
    Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (showHeaderSection)
          ScreenHeaderSection(
            userName: userName,
            isAuthenticated: isAuthenticated,
          ),
        Expanded(child: body),
      ],
    );

    if (onRefresh != null) {
      content = RefreshIndicator(
        onRefresh: onRefresh!,
        child: content,
      );
    }

    return Padding(
      padding: fixedBodyPadding,
      child: content,
    );
  }
}
