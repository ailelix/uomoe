import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

/// Theme extension carrying resolved motion settings (such as whether motion
/// should be reduced).
@immutable
class AppMotionTheme extends ThemeExtension<AppMotionTheme> {
  const AppMotionTheme({this.reduceMotion = false});

  /// Whether user preference or system accessibility requests reduced motion.
  final bool reduceMotion;

  @override
  AppMotionTheme copyWith({bool? reduceMotion}) {
    return AppMotionTheme(reduceMotion: reduceMotion ?? this.reduceMotion);
  }

  @override
  AppMotionTheme lerp(AppMotionTheme? other, double t) {
    if (other == null) return this;
    return AppMotionTheme(
      reduceMotion: t < 0.5 ? reduceMotion : other.reduceMotion,
    );
  }
}

/// Default simulation tolerance used to compute spring settling times for
/// [SpringCurve].
const Tolerance defaultSpringCurveTolerance = Tolerance(
  distance: 1e-3,
  velocity: 1e-2,
);

/// A monotonic [Curve] sampled from a 0 -> 1 [SpringSimulation] over its
/// settling [duration].
///
/// Output values are clamped to `[0.0, 1.0]` and constrained to be monotonically
/// non-decreasing so lightly underdamped standard springs (such as
/// [Springs.standardDefaultSpatial] with damping ratio 0.9) do not overshoot or
/// bounce.
class SpringCurve extends Curve {
  /// Samples [spring] from 0.0 to 1.0 until it settles within [tolerance].
  factory SpringCurve(
    SpringDescription spring, {
    Tolerance tolerance = defaultSpringCurveTolerance,
    int sampleCount = 256,
    Duration maxDuration = const Duration(milliseconds: 2000),
  }) {
    assert(sampleCount >= 2);
    final sim = SpringSimulation(spring, 0.0, 1.0, 0.0, tolerance: tolerance);
    final settleMs = _findSettleMilliseconds(
      sim,
      maxMs: maxDuration.inMilliseconds,
    );
    final settleSeconds = settleMs / Duration.millisecondsPerSecond;

    final samples = List<double>.filled(sampleCount + 1, 0.0);
    var runningMax = 0.0;
    for (var i = 1; i <= sampleCount; i++) {
      final t = (i / sampleCount) * settleSeconds;
      final raw = sim.x(t).clamp(0.0, 1.0);
      if (raw > runningMax) {
        runningMax = raw;
      }
      samples[i] = runningMax;
    }

    final endValue = samples[sampleCount];
    if (endValue > 0.0 && endValue < 1.0) {
      for (var i = 1; i < sampleCount; i++) {
        samples[i] = (samples[i] / endValue).clamp(0.0, 1.0);
      }
    }
    samples[sampleCount] = 1.0;

    return SpringCurve._(
      spring: spring,
      duration: Duration(milliseconds: settleMs),
      samples: List<double>.unmodifiable(samples),
    );
  }

  const SpringCurve._({
    required this.spring,
    required this.duration,
    required this._samples,
  });

  /// The source spring description.
  final SpringDescription spring;

  /// Computed settling duration for this spring.
  final Duration duration;

  final List<double> _samples;

  /// Cached curve for [Springs.standardDefaultSpatial].
  static final SpringCurve standardDefaultSpatial = SpringCurve(
    Springs.standardDefaultSpatial,
  );

  /// Cached curve for [Springs.standardDefaultEffects].
  static final SpringCurve standardDefaultEffects = SpringCurve(
    Springs.standardDefaultEffects,
  );

  static int _findSettleMilliseconds(
    SpringSimulation sim, {
    required int maxMs,
  }) {
    for (var ms = 1; ms <= maxMs; ms++) {
      final t = ms / Duration.millisecondsPerSecond;
      if (sim.isDone(t) && sim.isDone(t + 0.01)) {
        return ms;
      }
    }
    return maxMs;
  }

  @override
  double transformInternal(double t) {
    final lastIndex = _samples.length - 1;
    final scaled = t * lastIndex;
    final index = scaled.floor();
    if (index >= lastIndex) return 1.0;
    final frac = scaled - index;
    return _samples[index] + (_samples[index + 1] - _samples[index]) * frac;
  }
}

/// Duration used for button corner-radius morphing (spec §5.4).
const Duration kButtonMorphDuration = Duration(milliseconds: 200);

/// Duration used for top-level tab fade-through transitions (spec §5.3).
const Duration kTabFadeThroughDuration = Duration(milliseconds: 300);

/// Duration used for transitions when reduced motion is active (spec §5.5).
const Duration kReducedMotionDuration = Duration(milliseconds: 100);

/// Page transition builder using M3E standard springs without bounce (spec §5.2).
///
/// Entering pages slide in from ~10% on the trailing edge while fading in;
/// underlying pages yield ~5% toward the leading edge while subtly dimming.
/// RTL reading directions are mirrored via [Directionality].
class M3ePageTransitionsBuilder extends PageTransitionsBuilder {
  const M3ePageTransitionsBuilder({
    this.allowSnapshotting = true,
    this.backgroundColor,
  });

  /// Whether to rasterize routes into a [SnapshotWidget] while animating.
  final bool allowSnapshotting;

  /// Background colour painted behind an opaque underlying route while fading.
  final Color? backgroundColor;

  static const double _enterSlideOffset = 0.10;
  static const double _exitSlideOffset = -0.05;
  static const double _secondaryMinOpacity = 0.85;

  static final double _effectsIntervalEnd =
      (SpringCurve.standardDefaultEffects.duration.inMicroseconds /
              SpringCurve.standardDefaultSpatial.duration.inMicroseconds)
          .clamp(0.1, 1.0);

  static final Curve _effectsCurve = Interval(
    0.0,
    _effectsIntervalEnd,
    curve: SpringCurve.standardDefaultEffects,
  );

  @override
  Duration get transitionDuration => SpringCurve.standardDefaultSpatial.duration;

  @override
  DelegatedTransitionBuilder? get delegatedTransition =>
      (
        BuildContext context,
        Animation<double> animation,
        Animation<double> secondaryAnimation,
        bool allowSnapshotting,
        Widget? child,
      ) => _buildDelegatedTransition(
        context: context,
        secondaryAnimation: secondaryAnimation,
        backgroundColor: backgroundColor,
        allowSnapshotting: allowSnapshotting && this.allowSnapshotting,
        linearTransition: ModalRoute.of(context)?.popGestureInProgress ?? false,
        child: child,
      );

  static Widget _buildDelegatedTransition({
    required BuildContext context,
    required Animation<double> secondaryAnimation,
    required Color? backgroundColor,
    required bool allowSnapshotting,
    required bool linearTransition,
    required Widget? child,
  }) {
    final textDirection = Directionality.of(context);
    final spatialCurve = linearTransition
        ? Curves.linear
        : SpringCurve.standardDefaultSpatial;
    final fadeCurve = linearTransition ? Curves.linear : _effectsCurve;

    final forwardSlideTween = Tween<Offset>(
      begin: const Offset(_exitSlideOffset, 0.0),
      end: Offset.zero,
    ).chain(CurveTween(curve: spatialCurve));

    final backwardSlideTween = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(_exitSlideOffset, 0.0),
    ).chain(CurveTween(curve: spatialCurve));

    final forwardFadeTween = Tween<double>(
      begin: _secondaryMinOpacity,
      end: 1.0,
    ).chain(CurveTween(curve: fadeCurve));

    final backwardFadeTween = Tween<double>(
      begin: 1.0,
      end: _secondaryMinOpacity,
    ).chain(CurveTween(curve: fadeCurve));

    final transition = DualTransitionBuilder(
      animation: ReverseAnimation(secondaryAnimation),
      forwardBuilder: (context, animation, child) {
        return FadeTransition(
          opacity: forwardFadeTween.animate(animation),
          child: SlideTransition(
            position: forwardSlideTween.animate(animation),
            textDirection: textDirection,
            transformHitTests: false,
            child: _TransitionSnapshot(
              animation: animation,
              allowSnapshotting: allowSnapshotting,
              child: child,
            ),
          ),
        );
      },
      reverseBuilder: (context, animation, child) {
        return FadeTransition(
          opacity: backwardFadeTween.animate(animation),
          child: SlideTransition(
            position: backwardSlideTween.animate(animation),
            textDirection: textDirection,
            transformHitTests: false,
            child: _TransitionSnapshot(
              animation: animation,
              allowSnapshotting: allowSnapshotting,
              child: child,
            ),
          ),
        );
      },
      child: child,
    );

    final isOpaque = ModalRoute.opaqueOf(context) ?? true;
    if (!isOpaque) {
      return transition;
    }

    return ListenableBuilder(
      listenable: secondaryAnimation,
      builder: (context, child) {
        return ColoredBox(
          color: secondaryAnimation.isAnimating
              ? (backgroundColor ?? ColorScheme.of(context).surface)
              : Colors.transparent,
          child: child,
        );
      },
      child: transition,
    );
  }

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final textDirection = Directionality.of(context);
    final linearTransition = route.popGestureInProgress;
    final spatialCurve = linearTransition
        ? Curves.linear
        : SpringCurve.standardDefaultSpatial;
    final fadeCurve = linearTransition ? Curves.linear : _effectsCurve;
    final canSnapshot = allowSnapshotting && route.allowSnapshotting;

    final forwardSlideTween = Tween<Offset>(
      begin: const Offset(_enterSlideOffset, 0.0),
      end: Offset.zero,
    ).chain(CurveTween(curve: spatialCurve));

    final backwardSlideTween = Tween<Offset>(
      begin: Offset.zero,
      end: const Offset(_enterSlideOffset, 0.0),
    ).chain(CurveTween(curve: spatialCurve));

    final fadeInTween = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).chain(CurveTween(curve: fadeCurve));

    final fadeOutTween = Tween<double>(
      begin: 1.0,
      end: 0.0,
    ).chain(CurveTween(curve: fadeCurve));

    final childWithGesture =
        Theme.of(context).platform == TargetPlatform.iOS &&
            !route.fullscreenDialog
        ? _EdgeBackGestureDetector<T>(route: route, child: child)
        : child;

    return DualTransitionBuilder(
      animation: animation,
      forwardBuilder: (context, animation, child) {
        return FadeTransition(
          opacity: fadeInTween.animate(animation),
          child: SlideTransition(
            position: forwardSlideTween.animate(animation),
            textDirection: textDirection,
            child: _TransitionSnapshot(
              animation: animation,
              allowSnapshotting: canSnapshot,
              child: child,
            ),
          ),
        );
      },
      reverseBuilder: (context, animation, child) {
        return IgnorePointer(
          ignoring: animation.status == AnimationStatus.forward,
          child: FadeTransition(
            opacity: fadeOutTween.animate(animation),
            child: SlideTransition(
              position: backwardSlideTween.animate(animation),
              textDirection: textDirection,
              child: _TransitionSnapshot(
                animation: animation,
                allowSnapshotting: canSnapshot,
                child: child,
              ),
            ),
          ),
        );
      },
      child: _buildDelegatedTransition(
        context: context,
        secondaryAnimation: secondaryAnimation,
        backgroundColor: backgroundColor,
        allowSnapshotting: canSnapshot,
        linearTransition: linearTransition,
        child: childWithGesture,
      ),
    );
  }
}

/// Reduced-motion page transition builder: 100ms pure fade with zero
/// displacement (spec §5.5).
class ReducedMotionPageTransitionsBuilder extends PageTransitionsBuilder {
  const ReducedMotionPageTransitionsBuilder();

  @override
  Duration get transitionDuration => kReducedMotionDuration;

  static final Animatable<double> _fadeInTween = Tween<double>(
    begin: 0.0,
    end: 1.0,
  ).chain(CurveTween(curve: Curves.easeOut));

  static final Animatable<double> _fadeOutTween = Tween<double>(
    begin: 1.0,
    end: 0.0,
  ).chain(CurveTween(curve: Curves.easeOut));

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final childWithGesture =
        Theme.of(context).platform == TargetPlatform.iOS &&
            !route.fullscreenDialog
        ? _EdgeBackGestureDetector<T>(route: route, child: child)
        : child;

    return DualTransitionBuilder(
      animation: animation,
      forwardBuilder: (context, animation, child) {
        return FadeTransition(
          opacity: _fadeInTween.animate(animation),
          child: child,
        );
      },
      reverseBuilder: (context, animation, child) {
        return IgnorePointer(
          ignoring: animation.status == AnimationStatus.forward,
          child: FadeTransition(
            opacity: _fadeOutTween.animate(animation),
            child: child,
          ),
        );
      },
      child: childWithGesture,
    );
  }
}

/// Builds the unified [PageTransitionsTheme] applied to every [TargetPlatform]
/// (spec §5.2, §5.5).
PageTransitionsTheme buildPageTransitionsTheme({bool reduceMotion = false}) {
  final PageTransitionsBuilder builder = reduceMotion
      ? const ReducedMotionPageTransitionsBuilder()
      : const M3ePageTransitionsBuilder();
  return PageTransitionsTheme(
    builders: {for (final platform in TargetPlatform.values) platform: builder},
  );
}

class _TransitionSnapshot extends StatefulWidget {
  const _TransitionSnapshot({
    required this.animation,
    required this.allowSnapshotting,
    this.child,
  });

  final Animation<double> animation;
  final bool allowSnapshotting;
  final Widget? child;

  @override
  State<_TransitionSnapshot> createState() => _TransitionSnapshotState();
}

class _TransitionSnapshotState extends State<_TransitionSnapshot> {
  final SnapshotController _controller = SnapshotController();

  bool get _useSnapshot => !kIsWeb && widget.allowSnapshotting;

  @override
  void initState() {
    super.initState();
    _addListeners(widget.animation);
    _updateSnapshotting();
  }

  void _addListeners(Animation<double> animation) {
    animation.addListener(_updateSnapshotting);
    animation.addStatusListener(_handleStatusChange);
  }

  void _removeListeners(Animation<double> animation) {
    animation.removeListener(_updateSnapshotting);
    animation.removeStatusListener(_handleStatusChange);
  }

  void _handleStatusChange(AnimationStatus _) => _updateSnapshotting();

  void _updateSnapshotting() {
    _controller.allowSnapshotting = _useSnapshot && widget.animation.isAnimating;
  }

  @override
  void didUpdateWidget(_TransitionSnapshot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      _removeListeners(oldWidget.animation);
      _addListeners(widget.animation);
    }
    _updateSnapshotting();
  }

  @override
  void dispose() {
    _removeListeners(widget.animation);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SnapshotWidget(
      controller: _controller,
      mode: SnapshotMode.permissive,
      autoresize: true,
      child: widget.child,
    );
  }
}

/// Edge-swipe back gesture detector preserving iOS swipe-to-pop without
/// predictive-back zoom (spec §5.2).
class _EdgeBackGestureDetector<T> extends StatefulWidget {
  const _EdgeBackGestureDetector({required this.route, required this.child});

  final PageRoute<T> route;
  final Widget child;

  @override
  State<_EdgeBackGestureDetector<T>> createState() =>
      _EdgeBackGestureDetectorState<T>();
}

class _EdgeBackGestureDetectorState<T>
    extends State<_EdgeBackGestureDetector<T>> {
  static const double _edgeWidth = 20.0;
  static const double _minFlingVelocity = 1.0;
  static const Duration _droppedSwipeDuration = Duration(milliseconds: 300);

  late final HorizontalDragGestureRecognizer _recognizer;
  _EdgeBackGestureController<T>? _gestureController;

  @override
  void initState() {
    super.initState();
    _recognizer = HorizontalDragGestureRecognizer(debugOwner: this)
      ..onStart = _handleDragStart
      ..onUpdate = _handleDragUpdate
      ..onEnd = _handleDragEnd
      ..onCancel = _handleDragCancel;
  }

  @override
  void dispose() {
    _recognizer.dispose();
    if (_gestureController != null) {
      final controller = _gestureController!;
      _gestureController = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (controller.navigator.mounted) {
          controller.navigator.didStopUserGesture();
        }
      });
    }
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (widget.route.popGestureEnabled) {
      _recognizer.addPointer(event);
    }
  }

  void _handleDragStart(DragStartDetails details) {
    assert(_gestureController == null);
    final route = widget.route;
    _gestureController = _EdgeBackGestureController<T>(
      navigator: route.navigator!,
      // ignore: invalid_use_of_protected_member
      controller: route.controller!,
      getIsActive: () => route.isActive,
      getIsCurrent: () => route.isCurrent,
    );
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final width = context.size?.width ?? 1.0;
    final delta = (details.primaryDelta ?? 0.0) / math.max(width, 1.0);
    _gestureController?.dragUpdate(_convertToLogical(delta));
  }

  void _handleDragEnd(DragEndDetails details) {
    final width = context.size?.width ?? 1.0;
    final velocity = details.velocity.pixelsPerSecond.dx / math.max(width, 1.0);
    _gestureController?.dragEnd(
      _convertToLogical(velocity),
      minFlingVelocity: _minFlingVelocity,
      droppedSwipeDuration: _droppedSwipeDuration,
    );
    _gestureController = null;
  }

  void _handleDragCancel() {
    _gestureController?.dragEnd(
      0.0,
      minFlingVelocity: _minFlingVelocity,
      droppedSwipeDuration: _droppedSwipeDuration,
    );
    _gestureController = null;
  }

  double _convertToLogical(double value) => switch (Directionality.of(context)) {
    TextDirection.rtl => -value,
    TextDirection.ltr => value,
  };

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final edgePadding = switch (Directionality.of(context)) {
      TextDirection.rtl => padding.right,
      TextDirection.ltr => padding.left,
    };
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        PositionedDirectional(
          start: 0.0,
          width: math.max(edgePadding, _edgeWidth),
          top: 0.0,
          bottom: 0.0,
          child: Listener(
            onPointerDown: _handlePointerDown,
            behavior: HitTestBehavior.translucent,
          ),
        ),
      ],
    );
  }
}

class _EdgeBackGestureController<T> {
  _EdgeBackGestureController({
    required this.navigator,
    required this.controller,
    required this.getIsActive,
    required this.getIsCurrent,
  }) {
    navigator.didStartUserGesture();
  }

  final NavigatorState navigator;
  final AnimationController controller;
  final ValueGetter<bool> getIsActive;
  final ValueGetter<bool> getIsCurrent;

  void dragUpdate(double delta) {
    controller.value -= delta;
  }

  void dragEnd(
    double velocity, {
    required double minFlingVelocity,
    required Duration droppedSwipeDuration,
  }) {
    final curve = SpringCurve.standardDefaultSpatial;
    final isCurrent = getIsCurrent();
    final bool animateForward;
    if (!isCurrent) {
      animateForward = getIsActive();
    } else if (velocity.abs() >= minFlingVelocity) {
      animateForward = velocity <= 0;
    } else {
      animateForward = controller.value > 0.5;
    }

    if (animateForward) {
      controller.animateTo(1.0, duration: droppedSwipeDuration, curve: curve);
    } else {
      if (isCurrent) {
        navigator.pop();
      }
      if (controller.isAnimating) {
        controller.animateBack(
          0.0,
          duration: droppedSwipeDuration,
          curve: curve,
        );
      }
    }

    if (controller.isAnimating) {
      late AnimationStatusListener statusListener;
      statusListener = (_) {
        navigator.didStopUserGesture();
        controller.removeStatusListener(statusListener);
      };
      controller.addStatusListener(statusListener);
    } else {
      navigator.didStopUserGesture();
    }
  }
}

/// Fade-through container for `StatefulShellRoute` branches that keeps every
/// branch mounted with `IndexedStack` semantics (spec §5.3, §5.5).
class FadeThroughBranchContainer extends StatefulWidget {
  const FadeThroughBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<FadeThroughBranchContainer> createState() =>
      _FadeThroughBranchContainerState();
}

class _FadeThroughBranchContainerState extends State<FadeThroughBranchContainer>
    with SingleTickerProviderStateMixin {
  late int _currentIndex = widget.currentIndex;
  int? _previousIndex;
  late final AnimationController _controller;

  static const double _enterStartScale = 0.92;
  static const double _splitPoint = 0.30;

  late final Animation<double> _outgoingOpacity =
      Tween<double>(begin: 1.0, end: 0.0)
          .chain(
            CurveTween(
              curve: Interval(
                0.0,
                _splitPoint,
                curve: SpringCurve.standardDefaultEffects,
              ),
            ),
          )
          .animate(_controller);

  late final Animation<double> _incomingOpacity =
      Tween<double>(begin: 0.0, end: 1.0)
          .chain(
            CurveTween(
              curve: Interval(
                _splitPoint,
                1.0,
                curve: SpringCurve.standardDefaultEffects,
              ),
            ),
          )
          .animate(_controller);

  late final Animation<double> _incomingScale =
      Tween<double>(begin: _enterStartScale, end: 1.0)
          .chain(
            CurveTween(
              curve: Interval(
                _splitPoint,
                1.0,
                curve: SpringCurve.standardDefaultSpatial,
              ),
            ),
          )
          .animate(_controller);

  late final Animation<double> _reducedOutgoingOpacity =
      Tween<double>(begin: 1.0, end: 0.0)
          .chain(CurveTween(curve: Curves.easeOut))
          .animate(_controller);

  late final Animation<double> _reducedIncomingOpacity =
      Tween<double>(begin: 0.0, end: 1.0)
          .chain(CurveTween(curve: Curves.easeOut))
          .animate(_controller);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: kTabFadeThroughDuration,
      value: 1.0,
    )..addStatusListener(_onAnimationStatus);
  }

  void _onAnimationStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed && _previousIndex != null) {
      setState(() {
        _previousIndex = null;
      });
    }
  }

  bool _shouldReduceMotion(BuildContext context) {
    final themeReduce =
        Theme.of(context).extension<AppMotionTheme>()?.reduceMotion ?? false;
    return themeReduce || MediaQuery.disableAnimationsOf(context);
  }

  @override
  void didUpdateWidget(FadeThroughBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex != oldWidget.currentIndex) {
      _previousIndex = oldWidget.currentIndex;
      _currentIndex = widget.currentIndex;
      final reduceMotion = _shouldReduceMotion(context);
      _controller.duration = reduceMotion
          ? kReducedMotionDuration
          : kTabFadeThroughDuration;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.removeStatusListener(_onAnimationStatus);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = _shouldReduceMotion(context);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final isAnimating = _controller.isAnimating;
        return Stack(
          fit: StackFit.expand,
          children: [
            for (var i = 0; i < widget.children.length; i++)
              _buildBranch(
                index: i,
                child: widget.children[i],
                isAnimating: isAnimating,
                reduceMotion: reduceMotion,
              ),
          ],
        );
      },
    );
  }

  Widget _buildBranch({
    required int index,
    required Widget child,
    required bool isAnimating,
    required bool reduceMotion,
  }) {
    final isCurrent = index == _currentIndex;
    final isPrevious = isAnimating && index == _previousIndex;

    final bool visible;
    if (isCurrent) {
      visible = true;
    } else if (isPrevious) {
      visible = reduceMotion || _controller.value < _splitPoint;
    } else {
      visible = false;
    }

    final Animation<double> opacity;
    final Animation<double> scale;
    if (!isAnimating) {
      opacity = kAlwaysCompleteAnimation;
      scale = kAlwaysCompleteAnimation;
    } else if (isCurrent) {
      opacity = reduceMotion ? _reducedIncomingOpacity : _incomingOpacity;
      scale = reduceMotion ? kAlwaysCompleteAnimation : _incomingScale;
    } else if (isPrevious) {
      opacity = reduceMotion ? _reducedOutgoingOpacity : _outgoingOpacity;
      scale = kAlwaysCompleteAnimation;
    } else {
      opacity = kAlwaysCompleteAnimation;
      scale = kAlwaysCompleteAnimation;
    }

    // Keep the wrapper tree shape constant for every branch slot so Flutter
    // never unmounts or resets a branch Navigator or its scroll controllers.
    return Offstage(
      offstage: !visible,
      child: TickerMode(
        enabled: isCurrent,
        child: IgnorePointer(
          ignoring: !isCurrent,
          child: FadeTransition(
            opacity: opacity,
            child: ScaleTransition(
              scale: scale,
              filterQuality: FilterQuality.medium,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Resolves state-driven corner-radius morphing for buttons (spec §5.4).
WidgetStateProperty<OutlinedBorder> morphingButtonShape({
  required OutlinedBorder normalShape,
  required double hoverFocusRadius,
  required double pressedRadius,
  required bool reduceMotion,
}) {
  if (reduceMotion) {
    return WidgetStatePropertyAll<OutlinedBorder>(normalShape);
  }
  final hoverFocusShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(hoverFocusRadius)),
  );
  final pressedShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(pressedRadius)),
  );
  return WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.disabled)) {
      return normalShape;
    }
    if (states.contains(WidgetState.pressed)) {
      return pressedShape;
    }
    if (states.contains(WidgetState.hovered) ||
        states.contains(WidgetState.focused)) {
      return hoverFocusShape;
    }
    return normalShape;
  });
}

/// Resolves state-driven corner-radius morphing for [FloatingActionButton]
/// (16 normal/disabled -> 12 hover/focus -> 8 pressed; spec §5.4).
WidgetStateOutlinedBorder morphingFabShape({required bool reduceMotion}) {
  const normalShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(16)),
  );
  if (reduceMotion) {
    return WidgetStateOutlinedBorder.resolveWith((_) => normalShape);
  }
  const hoverFocusShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(12)),
  );
  const pressedShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(8)),
  );
  return WidgetStateOutlinedBorder.resolveWith((states) {
    if (states.contains(WidgetState.disabled)) {
      return normalShape;
    }
    if (states.contains(WidgetState.pressed)) {
      return pressedShape;
    }
    if (states.contains(WidgetState.hovered) ||
        states.contains(WidgetState.focused)) {
      return hoverFocusShape;
    }
    return normalShape;
  });
}

ButtonStyle _pillButtonMotionStyle({required bool reduceMotion}) {
  return ButtonStyle(
    animationDuration: kButtonMorphDuration,
    shape: morphingButtonShape(
      normalShape: const StadiumBorder(),
      hoverFocusRadius: 14,
      pressedRadius: 10,
      reduceMotion: reduceMotion,
    ),
  );
}

FilledButtonThemeData buildFilledButtonTheme({required bool reduceMotion}) =>
    FilledButtonThemeData(style: _pillButtonMotionStyle(reduceMotion: reduceMotion));

OutlinedButtonThemeData buildOutlinedButtonTheme({required bool reduceMotion}) =>
    OutlinedButtonThemeData(
      style: _pillButtonMotionStyle(reduceMotion: reduceMotion),
    );

TextButtonThemeData buildTextButtonTheme({required bool reduceMotion}) =>
    TextButtonThemeData(style: _pillButtonMotionStyle(reduceMotion: reduceMotion));

ElevatedButtonThemeData buildElevatedButtonTheme({required bool reduceMotion}) =>
    ElevatedButtonThemeData(
      style: _pillButtonMotionStyle(reduceMotion: reduceMotion),
    );

IconButtonThemeData buildIconButtonTheme({required bool reduceMotion}) =>
    IconButtonThemeData(style: _pillButtonMotionStyle(reduceMotion: reduceMotion));

FloatingActionButtonThemeData buildFloatingActionButtonTheme({
  required bool reduceMotion,
}) => FloatingActionButtonThemeData(
  shape: morphingFabShape(reduceMotion: reduceMotion),
);

SegmentedButtonThemeData buildSegmentedButtonTheme({required bool reduceMotion}) =>
    SegmentedButtonThemeData(
      style: _pillButtonMotionStyle(reduceMotion: reduceMotion),
    );
