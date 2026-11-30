import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:req_vex/presentation/controls/vex_button.dart';
import 'package:req_vex/presentation/theme/vex_theme.dart';

void main() {
  testWidgets('button fades without a dark hover frame or snapping its ink', (
    tester,
  ) async {
    final focus = FocusManager.instance;
    final originalStrategy = focus.highlightStrategy;
    addTearDown(() => focus.highlightStrategy = originalStrategy);
    focus.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    var selected = false;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: StatefulBuilder(
            builder: (context, setState) => VexButton(
              label: 'Headers',
              glyph: LucideIcons300.code,
              selected: selected,
              onPress: () => setState(() => selected = true),
              child: const Text('Headers'),
            ),
          ),
        ),
      ),
    );
    final button = find.byType(VexButton);
    Color fill() {
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: button, matching: find.byType(DecoratedBox)),
      );
      return (box.decoration as BoxDecoration).color!;
    }

    Color? labelColor() =>
        DefaultTextStyle.of(tester.element(find.text('Headers'))).style.color;

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await tester.pump();
    await mouse.moveTo(tester.getCenter(button));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));

    final entering = fill();
    expect(entering.a, greaterThan(0));
    expect(entering.a, lessThan(1));
    expect(entering.withAlpha(255), VexTheme.active);

    await mouse.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));
    expect(fill().a, lessThan(entering.a));
    expect(fill().withAlpha(255), VexTheme.active);
    await tester.pumpAndSettle();

    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 70));

    final ink = labelColor();
    expect(ink, isNot(equals(VexTheme.ink)));
    expect(ink, isNot(equals(VexTheme.accent)));
    expect(IconTheme.of(tester.element(find.byType(Icon))).color, ink);

    await tester.pumpAndSettle();
    expect(labelColor(), VexTheme.accent);
    expect(fill(), VexTheme.active);
    await mouse.removePointer();
  });
}
