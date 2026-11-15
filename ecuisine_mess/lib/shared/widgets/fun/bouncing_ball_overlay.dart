import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Ball under gravity that bounces elastically off the four edges of
/// [bounds] forever. Mechanical energy is pinned to [targetEnergy] on every
/// floor bounce so integration drift never grows or decays the bounce.
class BallPhysics extends ChangeNotifier {
  BallPhysics({required this.position, required this.velocity});

  static const double radius = 22;
  static const double gravity = 1800;
  static const double maxSpeed = 3000;
  static const double clickImpulse = 1200;
  static const double _maxStep = 1 / 30;

  Offset position;
  Offset velocity;
  Size bounds = Size.zero;
  double targetEnergy = 0;

  double get _floor => bounds.height - radius;
  double get _right => bounds.width - radius;

  double get energy =>
      0.5 * velocity.distanceSquared + gravity * (_floor - position.dy);

  bool contains(Offset p) => (p - position).distance <= radius;

  void resize(Size size) {
    if (size == bounds) return;
    bounds = size;
    position = Offset(
      position.dx.clamp(radius, math.max(radius, _right)),
      position.dy.clamp(radius, math.max(radius, _floor)),
    );
    targetEnergy = energy;
  }

  void step(double dt) {
    if (bounds.isEmpty) return;
    final h = math.min(dt, _maxStep);
    var vx = velocity.dx;
    // Exact kinematics under constant gravity — no integration error in flight.
    var x = position.dx + vx * h;
    var y = position.dy + velocity.dy * h + 0.5 * gravity * h * h;
    var vy = velocity.dy + gravity * h;

    if (x < radius) {
      x = radius;
      vx = vx.abs();
    } else if (x > _right) {
      x = _right;
      vx = -vx.abs();
    }
    if (y < radius) {
      y = radius;
      vy = vy.abs();
    } else if (y > _floor) {
      y = _floor;
      final vySq = 2 * targetEnergy - vx * vx;
      vy = -(vySq > 0 ? math.sqrt(vySq) : vy.abs());
    }

    position = Offset(x, y);
    velocity = Offset(vx, vy);
    notifyListeners();
  }

  /// Cursor swept from [from] to [to] at [pointerVelocity]. If the sweep
  /// touches the ball, it gets an elastic kick off the moving cursor.
  void pointerMoved(Offset from, Offset to, Offset pointerVelocity) {
    final contact = _closestPointOnSegment(from, to, position);
    final delta = position - contact;
    final dist = delta.distance;
    if (dist > radius) return;

    final n = dist == 0 ? _fallbackNormal(pointerVelocity) : delta / dist;
    final rel = velocity - pointerVelocity;
    final approach = rel.dx * n.dx + rel.dy * n.dy;
    if (approach < 0) velocity -= n * (2 * approach);
    position = contact + n * (radius + 1);
    _afterHit();
  }

  /// Click inside the ball flicks it away from the click point.
  void pointerDown(Offset p) {
    if (!contains(p)) return;
    final delta = position - p;
    final n = delta.distance == 0
        ? const Offset(0, -1)
        : delta / delta.distance;
    velocity += n * clickImpulse;
    _afterHit();
  }

  void _afterHit() {
    final speed = velocity.distance;
    if (speed > maxSpeed) velocity = velocity * (maxSpeed / speed);
    position = Offset(
      position.dx.clamp(radius, math.max(radius, _right)),
      position.dy.clamp(radius, math.max(radius, _floor)),
    );
    targetEnergy = energy;
    notifyListeners();
  }

  static Offset _fallbackNormal(Offset pointerVelocity) {
    final d = pointerVelocity.distance;
    return d == 0 ? const Offset(0, -1) : pointerVelocity / d;
  }

  static Offset _closestPointOnSegment(Offset a, Offset b, Offset p) {
    final ab = b - a;
    final lenSq = ab.distanceSquared;
    if (lenSq == 0) return a;
    final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / lenSq).clamp(0, 1);
    return a + ab * t.toDouble();
  }
}

/// Full-window layer that runs [BallPhysics]. Only the ball itself takes
/// hits; everywhere else pointer events fall through to the app below, while
/// hover/move events are still observed so the cursor can swat the ball.
class BouncingBallOverlay extends StatefulWidget {
  const BouncingBallOverlay({required this.spawnAt, super.key});

  /// Spawn point in this overlay's local coordinates.
  final Offset spawnAt;

  @override
  State<BouncingBallOverlay> createState() => _BouncingBallOverlayState();
}

class _BouncingBallOverlayState extends State<BouncingBallOverlay>
    with SingleTickerProviderStateMixin {
  late final BallPhysics _physics;
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  Offset? _lastPointer;
  Duration _lastPointerTime = Duration.zero;
  bool _overBall = false;

  @override
  void initState() {
    super.initState();
    _physics = BallPhysics(
      position: widget.spawnAt,
      velocity: const Offset(650, -200),
    );
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _physics.dispose();
    super.dispose();
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    _physics.step(dt);
    _updateCursor();
  }

  void _onPointerMove(PointerEvent event) {
    final p = event.localPosition;
    final prev = _lastPointer;
    final dt = (event.timeStamp - _lastPointerTime).inMicroseconds / 1e6;
    _lastPointer = p;
    _lastPointerTime = event.timeStamp;
    if (prev != null && dt > 0 && dt < 0.1) {
      _physics.pointerMoved(prev, p, (p - prev) / dt);
    }
    _updateCursor();
  }

  void _updateCursor() {
    final p = _lastPointer;
    final over = p != null && _physics.contains(p);
    if (over != _overBall) setState(() => _overBall = over);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        _physics.resize(constraints.biggest);
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerHover: _onPointerMove,
          onPointerMove: _onPointerMove,
          onPointerDown: (e) => _physics.pointerDown(e.localPosition),
          child: MouseRegion(
            opaque: false,
            cursor: _overBall ? SystemMouseCursors.grab : MouseCursor.defer,
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _BallPainter(_physics, scheme),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BallPainter extends CustomPainter {
  _BallPainter(this.physics, this.scheme) : super(repaint: physics);

  final BallPhysics physics;
  final ColorScheme scheme;

  @override
  void paint(Canvas canvas, Size size) {
    const r = BallPhysics.radius;
    final c = physics.position;

    canvas.drawCircle(
      c + const Offset(0, 6),
      r,
      Paint()
        ..color = scheme.shadow.withValues(alpha: .25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.35, -.4),
          radius: .9,
          colors: [scheme.primaryContainer, scheme.primary],
        ).createShader(rect),
    );
    canvas.drawCircle(
      c + const Offset(-r * .35, -r * .4),
      r * .22,
      Paint()..color = scheme.onPrimary.withValues(alpha: .55),
    );
  }

  @override
  bool hitTest(Offset position) => physics.contains(position);

  @override
  bool shouldRepaint(_BallPainter old) =>
      old.physics != physics || old.scheme != scheme;
}
