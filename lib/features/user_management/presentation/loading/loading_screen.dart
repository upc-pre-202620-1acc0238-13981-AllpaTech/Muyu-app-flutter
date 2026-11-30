import 'package:flutter/material.dart';

import '../../../../core/theme/muyu_colors.dart';

/// Kotlin `LoadingScreen`: three pulsing dots after sign-in.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key, this.onDone});

  final VoidCallback? onDone;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
      ..repeat();
    Future<void>.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) widget.onDone?.call();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Opacity(
                    opacity: ((_controller.value + i / 3) % 1).clamp(0.25, 1),
                    child: const CircleAvatar(radius: 8, backgroundColor: MuyuColors.forest),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
