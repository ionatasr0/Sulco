import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sulco/disc.dart';
import 'package:sulco/turntable_screen.dart';
import 'package:sulco/vinyl.dart';

void main() {
  testWidgets('a vitrola cabe na tela, gira e para', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('sulco/phone'),
      (_) async => null,
    );
    const track = Track(id: 1, title: 'Sal na Janela', artist: 'Os Faroleiros', uri: 'x', durationMs: 245000);
    Widget page(bool playing) => MaterialApp(
          home: Scaffold(
            body: Column(children: [
              Turntable(
                track: track,
                playing: playing,
                position: Stream.value(const Duration(seconds: 82)),
                showCover: false,
              ),
              Dial(
                total: track.duration,
                position: Stream.value(const Duration(seconds: 82)),
                onSeek: (_) async {},
              ),
            ]),
          ),
        );
    double turns() => tester
        .widget<RotationTransition>(
          find.descendant(of: find.byType(Turntable), matching: find.byType(RotationTransition)).first,
        )
        .turns
        .value;

    await tester.pumpWidget(page(true));
    await tester.pump(const Duration(milliseconds: 100));
    final before = turns();
    await tester.pump(const Duration(milliseconds: 450));
    expect(turns(), isNot(before));
    expect(find.text('1:22'), findsOneWidget);

    await tester.pumpWidget(page(false));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('o braço vai da borda ao centro e volta pro descanso', () {
    expect(armAngle(playing: false, progress: 0.5), 0);
    expect(armAngle(playing: true, progress: 0), closeTo(10.7, 0.01));
    expect(armAngle(playing: true, progress: 1), closeTo(33.9, 0.01));
  });
}
