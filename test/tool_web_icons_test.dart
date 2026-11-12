// Icon tool: renders the official PacketCare emblem (PacketCareLogoMark) to
// the web app icons. Skipped unless ICON_DIR is given:
//   flutter test test/tool_web_icons_test.dart --dart-define=ICON_DIR=web/icons
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/widgets/app_logo.dart';

const _dir = String.fromEnvironment('ICON_DIR');

Future<void> _render(
  WidgetTester tester,
  String file,
  double size, {
  bool maskable = false,
}) async {
  tester.view.physicalSize = Size(size, size);
  tester.view.devicePixelRatio = 1;
  final key = GlobalKey();
  // Maskable icons need the emblem inside the central 80% safe zone.
  final mark = maskable ? size * 0.72 : size;
  await tester.pumpWidget(
    RepaintBoundary(
      key: key,
      child: Container(
        width: size,
        height: size,
        color: maskable ? Colors.white : Colors.transparent,
        alignment: Alignment.center,
        child: PacketCareLogoMark(size: mark, showGlow: false),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_dir/$file').writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('web icons', (tester) async {
    if (_dir.isEmpty) return;
    await _render(tester, 'Icon-192.png', 192);
    await _render(tester, 'Icon-512.png', 512);
    await _render(tester, 'Icon-maskable-192.png', 192, maskable: true);
    await _render(tester, 'Icon-maskable-512.png', 512, maskable: true);
    addTearDown(tester.view.reset);
  });
}
