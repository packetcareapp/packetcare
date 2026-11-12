import 'package:flutter/material.dart';

import '../config/app_theme.dart';

/// Presentation variants for [PacketCareLogo].
enum PacketCareLogoVariant {
  /// Displays only the branded icon badge.
  badgeOnly,

  /// Displays the badge with title and subtitle side-by-side in a Row.
  horizontal,

  /// Displays the badge with title and subtitle centered below in a Column.
  vertical,
}

/// Official branded logo widget for Packet Care.
///
/// Features a high-fidelity vector emblem combining the protective health shield,
/// clinical cross, and maternal/child care heart motif with smooth gradients
/// and edge-to-edge crispness at any resolution.
class PacketCareLogo extends StatelessWidget {
  const PacketCareLogo({
    super.key,
    this.size = 40.0,
    this.variant = PacketCareLogoVariant.horizontal,
    this.title = 'PACKET CARE',
    this.subtitle = 'Maternal & Child Health Care',
    this.isDarkBackground = true,
    this.showGlow = true,
    this.onTap,
    this.heroTag,
  });

  /// Factory constructor for just the icon badge.
  const PacketCareLogo.badge({
    super.key,
    this.size = 40.0,
    this.showGlow = true,
    this.onTap,
    this.heroTag,
  }) : variant = PacketCareLogoVariant.badgeOnly,
       title = 'PACKET CARE',
       subtitle = 'Maternal & Child Health Care',
       isDarkBackground = true;

  /// Factory constructor for a vertical centered layout.
  const PacketCareLogo.vertical({
    super.key,
    this.size = 56.0,
    this.title = 'PACKET CARE',
    this.subtitle = 'Maternal & Child Health Care',
    this.isDarkBackground = false,
    this.showGlow = true,
    this.onTap,
    this.heroTag,
  }) : variant = PacketCareLogoVariant.vertical;

  /// Factory constructor for horizontal row layout.
  const PacketCareLogo.horizontal({
    super.key,
    this.size = 36.0,
    this.title = 'PACKET CARE',
    this.subtitle = 'Maternal & Child Health Care',
    this.isDarkBackground = true,
    this.showGlow = true,
    this.onTap,
    this.heroTag,
  }) : variant = PacketCareLogoVariant.horizontal;

  /// Diameter/size of the logo badge.
  final double size;

  /// Layout configuration (badge only, horizontal, vertical).
  final PacketCareLogoVariant variant;

  /// Primary title (defaults to "PACKET CARE").
  final String title;

  /// Subtitle or location tag (e.g. "Maternal & Child Health Care" or "Barangay Puyat, Carmen").
  final String subtitle;

  /// Whether the logo is placed on a dark/gradient surface.
  final bool isDarkBackground;

  /// Whether to render a soft ambient glow shadow behind the badge.
  final bool showGlow;

  /// Optional tap handler.
  final VoidCallback? onTap;

  /// Optional Hero tag for screen transitions.
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    Widget mark = PacketCareLogoMark(size: size, showGlow: showGlow);

    if (heroTag != null) {
      mark = Hero(tag: heroTag!, child: mark);
    }

    if (variant == PacketCareLogoVariant.badgeOnly) {
      if (onTap != null) {
        return GestureDetector(onTap: onTap, child: mark);
      }
      return mark;
    }

    final titleColor = isDarkBackground ? Colors.white : AppColors.textPrimary;
    final subtitleColor = isDarkBackground
        ? Colors.white.withValues(alpha: 0.82)
        : AppColors.textSecondary;

    final titleStyle = TextStyle(
      color: titleColor,
      fontWeight: FontWeight.w900,
      fontSize: size * 0.38,
      letterSpacing: 1.2,
      height: 1.1,
    );

    final subtitleStyle = TextStyle(
      color: subtitleColor,
      fontWeight: FontWeight.w500,
      fontSize: (size * 0.27).clamp(10.0, 13.5),
      height: 1.2,
    );

    Widget content;
    if (variant == PacketCareLogoVariant.horizontal) {
      content = Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          mark,
          SizedBox(width: size * 0.32),
          Flexible(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: titleStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: subtitleStyle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      );
    } else {
      content = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          mark,
          SizedBox(height: size * 0.25),
          Text(title, style: titleStyle, textAlign: TextAlign.center),
          const SizedBox(height: 3),
          Text(subtitle, style: subtitleStyle, textAlign: TextAlign.center),
        ],
      );
    }

    if (onTap != null) {
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: content,
      );
    }
    return content;
  }
}

/// The stand-alone vector badge mark for Packet Care.
class PacketCareLogoMark extends StatelessWidget {
  const PacketCareLogoMark({super.key, this.size = 40.0, this.showGlow = true});

  final double size;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.26),
        boxShadow: showGlow
            ? [
                BoxShadow(
                  color: const Color(0xFF2563EB).withValues(alpha: 0.28),
                  blurRadius: size * 0.28,
                  offset: Offset(0, size * 0.08),
                ),
                BoxShadow(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.18),
                  blurRadius: size * 0.20,
                  offset: Offset(0, size * 0.04),
                ),
              ]
            : null,
      ),
      child: CustomPaint(
        size: Size(size, size),
        painter: _PacketCareEmblemPainter(),
      ),
    );
  }
}

/// Custom vector painter rendering the emblem:
/// Rounded Squircle + Multi-stop Gradient + Subtle Bevel + Protective Shield + Medical Cross & Care Dot.
class _PacketCareEmblemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final rect = Rect.fromLTWH(0, 0, w, h);
    final r = w * 0.26;

    // 1. Base Squircle Shape
    final squircleRRect = RRect.fromRectAndRadius(rect, Radius.circular(r));

    // 2. Multi-stop Gradient Background
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF1E3A8A), // Deep Royal/Navy Blue
          Color(0xFF2563EB), // Vibrant Electric Medical Blue
          Color(0xFF0284C7), // Sky Blue Accent
          Color(0xFF0D9488), // Emerald / Teal Health
        ],
        stops: [0.0, 0.42, 0.76, 1.0],
      ).createShader(rect);
    canvas.drawRRect(squircleRRect, bgPaint);

    // 3. Subtle Gloss Highlight on Top Half
    final glossPath = Path()
      ..moveTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..lineTo(w, h * 0.46)
      ..cubicTo(w * 0.65, h * 0.52, w * 0.35, h * 0.42, 0, h * 0.48)
      ..close();

    final glossPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h * 0.5));
    canvas.drawPath(glossPath, glossPaint);

    // 4. Subtle Outer Border Stroke
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.032).clamp(1.0, 3.5)
      ..color = Colors.white.withValues(alpha: 0.32);
    canvas.drawRRect(squircleRRect, borderPaint);

    // 5. Protective Health Shield Silhouette
    final cx = w * 0.5;
    final top = h * 0.21;
    final sw = w * 0.26;
    final midY = h * 0.47;
    final botY = h * 0.78;

    final shieldPath = Path()
      ..moveTo(cx - sw, top)
      ..lineTo(cx + sw, top)
      ..cubicTo(cx + sw * 1.02, midY, cx + sw * 0.45, botY * 0.92, cx, botY)
      ..cubicTo(cx - sw * 0.45, botY * 0.92, cx - sw * 1.02, midY, cx - sw, top)
      ..close();

    // Shield subtle translucent fill
    final shieldFillPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;
    canvas.drawPath(shieldPath, shieldFillPaint);

    // Shield stroke
    final shieldStrokePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.90)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.042).clamp(1.2, 4.0)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(shieldPath, shieldStrokePaint);

    // 6. Medical Cross Inside Shield
    final crossW = w * 0.082;
    final crossL = w * 0.25;
    final crossY = h * 0.33;

    final crossPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // Vertical Bar (rounded pill)
    final vRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, crossY + crossL * 0.5),
        width: crossW,
        height: crossL,
      ),
      Radius.circular(crossW * 0.5),
    );
    canvas.drawRRect(vRect, crossPaint);

    // Horizontal Bar (rounded pill)
    final hRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, crossY + crossL * 0.5),
        width: crossL,
        height: crossW,
      ),
      Radius.circular(crossW * 0.5),
    );
    canvas.drawRRect(hRect, crossPaint);

    // 7. Center Care Dot / Vaccine Droplet (Emerald Health Accent)
    final dotRadius = (w * 0.038).clamp(1.2, 5.0);
    final dotPaint = Paint()
      ..color = const Color(0xFF10B981)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(cx, crossY + crossL * 0.5), dotRadius, dotPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
