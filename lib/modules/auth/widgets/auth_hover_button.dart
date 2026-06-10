import 'package:flutter/material.dart';

class AuthHoverButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color baseColor;
  final Color hoverColor;
  final Color textColor;
  final bool isLoading;

  const AuthHoverButton({
    super.key,
    required this.label,
    required this.onPressed,
    required this.baseColor,
    required this.hoverColor,
    required this.textColor,
    this.icon,
    this.isLoading = false,
  });

  @override
  State<AuthHoverButton> createState() => _AuthHoverButtonState();
}

class _AuthHoverButtonState extends State<AuthHoverButton> {
  bool _hovered = false;
  bool _pressed = false;

  void _setHover(bool value) {
    if (_hovered == value) return;
    setState(() => _hovered = value);
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null || widget.isLoading;
    final color = disabled
        ? widget.baseColor.withAlpha(128)
        : (_hovered ? widget.hoverColor : widget.baseColor);
    final scale = _pressed ? 0.98 : (_hovered ? 1.01 : 1.0);

    return MouseRegion(
      onEnter: (_) => _setHover(true),
      onExit: (_) => _setHover(false),
      child: GestureDetector(
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: disabled ? null : widget.onPressed,
        child: AnimatedScale(
          duration: const Duration(milliseconds: 120),
          scale: scale,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: color.withAlpha(90),
                  blurRadius: _hovered ? 16 : 10,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (widget.isLoading)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(widget.textColor),
                    ),
                  )
                else if (widget.icon != null)
                  Icon(widget.icon, color: widget.textColor, size: 20),
                if (widget.icon != null || widget.isLoading) const SizedBox(width: 10),
                Text(
                  widget.label,
                  style: TextStyle(
                    color: widget.textColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
