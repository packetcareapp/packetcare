import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paket_care/config/app_config.dart';
import 'package:paket_care/config/app_theme.dart';
import 'package:paket_care/widgets/app_logo.dart';

void main() {
  group('Packet Care Branding & Logo Tests', () {
    test('AppConfig.appName is strictly Packet Care', () {
      expect(AppConfig.appName, equals('Packet Care'));
    });

    testWidgets('PacketCareLogo renders horizontal variant with title and subtitle', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: PacketCareLogo(
              size: 40,
              variant: PacketCareLogoVariant.horizontal,
            ),
          ),
        ),
      );

      expect(find.text('PACKET CARE'), findsOneWidget);
      expect(find.text('Maternal & Child Health Care'), findsOneWidget);
      expect(find.byType(PacketCareLogoMark), findsOneWidget);
    });

    testWidgets('PacketCareLogo.badge renders emblem mark only', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: PacketCareLogo.badge(size: 32),
          ),
        ),
      );

      expect(find.text('PACKET CARE'), findsNothing);
      expect(find.byType(PacketCareLogoMark), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets('PacketCareLogo.vertical renders centered mark and labels', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: PacketCareLogo.vertical(
              size: 60,
              title: 'PACKET CARE',
              subtitle: 'Barangay Puyat, Carmen',
            ),
          ),
        ),
      );

      expect(find.text('PACKET CARE'), findsOneWidget);
      expect(find.text('Barangay Puyat, Carmen'), findsOneWidget);
      expect(find.byType(PacketCareLogoMark), findsOneWidget);
    });
  });
}

