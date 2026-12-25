import 'package:flutter/material.dart';

import 'app_motion_tokens.dart';

/// App-wide page transition: fade + a short slide from the reading-start
/// side (mirrored in RTL), installed through [ThemeData] so every
/// [MaterialPageRoute] in the app shares it. Under reduced motion the
/// new page simply appears.
class MidadPageTransitionsBuilder extends PageTransitionsBuilder {
  const MidadPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final slide = Tween<Offset>(
      begin: Offset(rtl ? -0.045 : 0.045, 0.012),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: animation, curve: AppMotionTokens.curve));
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.75, curve: Curves.easeOut),
    );
    // The page underneath eases back very slightly, which keeps the
    // stack readable without a heavy parallax.
    final secondary = Tween<double>(begin: 1, end: 0.985).animate(
      CurvedAnimation(parent: secondaryAnimation, curve: AppMotionTokens.curve),
    );
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(
        position: slide,
        child: ScaleTransition(scale: secondary, child: child),
      ),
    );
  }
}

/// Gentle one-shot entrance for a section: fades in while rising a few
/// pixels. [index] staggers siblings; the delay is capped so a long
/// page never feels like it is loading in slow motion. Under reduced
/// motion the child is shown immediately at full opacity.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration? duration;

  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.duration,
  });

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration ?? AppMotionTokens.normal,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
      return;
    }
    final delay = AppMotionTokens.stagger * widget.index.clamp(0, 6);
    if (delay == Duration.zero) {
      _controller.forward();
    } else {
      Future<void>.delayed(delay, () {
        if (mounted) _controller.forward();
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: AppMotionTokens.curve,
    );
    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) => Opacity(
        opacity: curved.value,
        child: Transform.translate(
          offset: Offset(0, 10 * (1 - curved.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}
