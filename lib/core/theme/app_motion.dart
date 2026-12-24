import 'package:flutter/material.dart';

/// Quiet, purposeful motion + Reduced Motion (BRD §3.10).
///
/// One motion language for the whole app: short fades with a small
/// directional slide, never bouncing or decorative loops. Every helper
/// here honours both the in-app Reduced Motion preference (the app root
/// folds it into [MediaQueryData.disableAnimations]) and the platform
/// setting, so a single check covers both.
class AppMotion {
  AppMotion._();

  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 260);
  static const slow = Duration(milliseconds: 420);

  /// Page pushes: a touch longer than in-page changes so the direction
  /// of travel reads clearly, still well under half a second.
  static const page = Duration(milliseconds: 320);

  static const curve = Curves.easeOutCubic;
  static const exitCurve = Curves.easeInCubic;

  /// Stagger step between sibling sections entering together.
  static const stagger = Duration(milliseconds: 45);

  /// Whether motion should be reduced for [context]. [preference] is the
  /// stored in-app setting when the caller has it at hand; the platform
  /// flag (which the app root also ORs with the preference) always wins.
  static bool isReduced(BuildContext context, {bool preference = false}) =>
      preference || MediaQuery.disableAnimationsOf(context);

  static Duration duration(
    BuildContext context,
    bool reducedMotion, [
    Duration base = normal,
  ]) => isReduced(context, preference: reducedMotion) ? Duration.zero : base;
}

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
    ).animate(CurvedAnimation(parent: animation, curve: AppMotion.curve));
    final fade = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.75, curve: Curves.easeOut),
    );
    // The page underneath eases back very slightly, which keeps the
    // stack readable without a heavy parallax.
    final secondary = Tween<double>(begin: 1, end: 0.985).animate(
      CurvedAnimation(parent: secondaryAnimation, curve: AppMotion.curve),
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
    duration: widget.duration ?? AppMotion.normal,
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
    final delay = AppMotion.stagger * widget.index.clamp(0, 6);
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
    final curved = CurvedAnimation(parent: _controller, curve: AppMotion.curve);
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
