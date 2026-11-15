import 'dart:ui';

import 'package:ecuisine_mess/shared/widgets/fun/bouncing_ball_overlay.dart';
import 'package:flutter_test/flutter_test.dart';

const _r = BallPhysics.radius;
const _size = Size(800, 600);

BallPhysics _ball(Offset position, Offset velocity) =>
    BallPhysics(position: position, velocity: velocity)..resize(_size);

void main() {
  test('reflects off the right wall and stays in bounds', () {
    final ball = _ball(
      Offset(_size.width - _r - 1, 300),
      const Offset(600, 0),
    );
    ball.step(1 / 60);
    expect(ball.velocity.dx, lessThan(0));
    expect(ball.position.dx, lessThanOrEqualTo(_size.width - _r));
  });

  test('keeps bouncing to the same height forever', () {
    final ball = _ball(const Offset(400, 100), const Offset(250, 0));
    final startTop = ball.position.dy;
    final peaks = <double>[];
    var prevVy = ball.velocity.dy;
    for (var i = 0; i < 3000; i++) {
      ball.step(1 / 60);
      // Apex: vertical velocity turns from upward to downward.
      if (prevVy < 0 && ball.velocity.dy >= 0) peaks.add(ball.position.dy);
      prevVy = ball.velocity.dy;
    }
    expect(peaks.length, greaterThan(5));
    final drop = _size.height - _r - startTop;
    for (final peak in peaks) {
      expect((peak - startTop).abs(), lessThan(drop * 0.02));
    }
  });

  test('cursor swept into the ball knocks it away from the cursor', () {
    final ball = _ball(const Offset(400, 300), Offset.zero);
    ball.pointerMoved(
      const Offset(340, 300),
      const Offset(395, 300),
      const Offset(1500, 0),
    );
    expect(ball.velocity.dx, greaterThan(1000));
    expect(ball.position.dx, greaterThan(395 + _r));
  });

  test('cursor passing outside the radius has no effect', () {
    final ball = _ball(const Offset(400, 300), Offset.zero);
    ball.pointerMoved(
      const Offset(300, 200),
      const Offset(500, 200),
      const Offset(1500, 0),
    );
    expect(ball.velocity, Offset.zero);
  });

  test('click inside flicks the ball, click outside does nothing', () {
    final ball = _ball(const Offset(400, 300), Offset.zero);
    ball.pointerDown(const Offset(100, 100));
    expect(ball.velocity, Offset.zero);

    ball.pointerDown(const Offset(390, 300));
    expect(ball.velocity.dx, closeTo(BallPhysics.clickImpulse, 1e-6));
  });

  test('shrinking the window pulls the ball back inside', () {
    final ball = _ball(const Offset(780, 580), Offset.zero);
    ball.resize(const Size(400, 300));
    expect(ball.position.dx, lessThanOrEqualTo(400 - _r));
    expect(ball.position.dy, lessThanOrEqualTo(300 - _r));
  });
}
