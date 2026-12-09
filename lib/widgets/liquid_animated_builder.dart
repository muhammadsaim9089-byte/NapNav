import 'package:flutter/material.dart';

/// A utility widget that wraps an AnimationController and rebuilds
/// its child using the provided builder.
class LiquidAnimatedBuilder extends StatefulWidget {
  final AnimationController animation;
  final Widget? child;
  final Widget Function(BuildContext, Widget?) builder;

  const LiquidAnimatedBuilder({
    super.key,
    required this.animation,
    required this.builder,
    this.child,
  });

  @override
  State<LiquidAnimatedBuilder> createState() => _LiquidAnimatedBuilderState();
}

class _LiquidAnimatedBuilderState extends State<LiquidAnimatedBuilder> {
  @override
  void initState() {
    super.initState();
    widget.animation.addListener(_handleChange);
  }

  @override
  void didUpdateWidget(LiquidAnimatedBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeListener(_handleChange);
      widget.animation.addListener(_handleChange);
    }
  }

  @override
  void dispose() {
    widget.animation.removeListener(_handleChange);
    super.dispose();
  }

  void _handleChange() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return widget.builder(context, widget.child);
  }
}
