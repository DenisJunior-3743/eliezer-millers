import 'package:flutter/material.dart';

class QuantityInputControl extends StatefulWidget {
  final double value;
  final double maxValue;
  final ValueChanged<double> onChanged;
  final Color decrementColor;
  final Color incrementColor;
  final double fieldWidth;

  const QuantityInputControl({
    super.key,
    required this.value,
    required this.maxValue,
    required this.onChanged,
    this.decrementColor = Colors.red,
    this.incrementColor = Colors.green,
    this.fieldWidth = 92,
  });

  @override
  State<QuantityInputControl> createState() => _QuantityInputControlState();
}

class _QuantityInputControlState extends State<QuantityInputControl> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _format(widget.value));
  }

  @override
  void didUpdateWidget(covariant QuantityInputControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _controller.value = TextEditingValue(
        text: _format(widget.value),
        selection: TextSelection.collapsed(offset: _format(widget.value).length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _format(double value) {
    if (value <= 0) return '0';
    if (value % 1 == 0) return value.toInt().toString();
    return value.toString();
  }

  void _applyInput(String raw) {
    final parsed = double.tryParse(raw.trim()) ?? 0;
    final clamped = parsed.clamp(0, widget.maxValue).toDouble();
    widget.onChanged(clamped);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          onPressed: widget.value > 0 ? () => widget.onChanged((widget.value - 1).clamp(0, widget.maxValue).toDouble()) : null,
          icon: const Icon(Icons.remove_circle_outline),
          color: widget.decrementColor,
        ),
        SizedBox(
          width: widget.fieldWidth,
          child: TextField(
            controller: _controller,
            textAlign: TextAlign.center,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            ),
            onSubmitted: _applyInput,
            onTapOutside: (_) => _applyInput(_controller.text),
          ),
        ),
        IconButton(
          onPressed: widget.value < widget.maxValue ? () => widget.onChanged((widget.value + 1).clamp(0, widget.maxValue).toDouble()) : null,
          icon: const Icon(Icons.add_circle_outline),
          color: widget.incrementColor,
        ),
      ],
    );
  }
}