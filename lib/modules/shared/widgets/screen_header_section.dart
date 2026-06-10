import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class ScreenHeaderSection extends StatefulWidget {
  final String? userName;
  final bool isAuthenticated;
  final double? height;
  final double logoSize;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;

  const ScreenHeaderSection({
    super.key,
    this.userName,
    this.isAuthenticated = true,
    this.height,
    this.logoSize = 120,
    this.margin = const EdgeInsets.only(bottom: 16),
    this.padding = const EdgeInsets.all(20),
  });

  @override
  State<ScreenHeaderSection> createState() => _ScreenHeaderSectionState();
}

class _ScreenHeaderSectionState extends State<ScreenHeaderSection>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _rotation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();
    _rotation = CurvedAnimation(parent: _controller, curve: Curves.linear);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      margin: widget.margin,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SizedBox(
        width: double.infinity,
        height: widget.height,
        child: Padding(
          padding: widget.padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Logo in circular container
              RotationTransition(
                turns: _rotation,
                child: Container(
                  width: widget.logoSize,
                  height: widget.logoSize,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(widget.logoSize * 0.3),
                    color: AppColors.primarySurface,
                    border: Border.all(
                      color: AppColors.primary,
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withAlpha(51),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(widget.logoSize * 0.26),
                    child: Image.asset(
                      'assets/icons/logo.png',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: AppColors.primarySurface,
                          child: Icon(
                            Icons.business,
                            size: widget.logoSize * 0.48,
                            color: AppColors.primary,
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Company name
              const Text(
                'ELIEZER MAIZE\nMILLERS',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                  height: 1.3,
                  letterSpacing: 0.5,
                ),
              ),
              if (widget.isAuthenticated && widget.userName != null) ...[
                const SizedBox(height: 16),
                const Divider(
                  color: AppColors.grey200,
                  thickness: 1,
                  height: 1,
                ),
                const SizedBox(height: 16),
                // Welcome message
                Text(
                  'Welcome, ${widget.userName}! 👋',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.secondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
