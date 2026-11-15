import 'package:ecuisine_mess/shared/widgets/fun/bouncing_ball_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('overlay paints and moves the ball', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Stack(
          children: [
            Positioned.fill(
              child: BouncingBallOverlay(spawnAt: Offset(100, 100)),
            ),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 100));
    final cp = tester.renderObject<RenderBox>(
      find
          .descendant(
            of: find.byType(BouncingBallOverlay),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    expect(cp, paints..circle());
  });
}
