import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SchoolLogo extends StatelessWidget {
  final String? url;
  final double size;
  const SchoolLogo({super.key, this.url, this.size = 88});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: cs.primaryContainer,
        borderRadius: BorderRadius.circular(size / 4),
      ),
      child: Icon(Icons.school, size: size / 2, color: cs.onPrimaryContainer),
    );
    if (url == null || url!.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size / 4),
      child: CachedNetworkImage(
        imageUrl: url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        placeholder: (_, __) => fallback,
        errorWidget: (_, __, ___) => fallback,
      ),
    );
  }
}

class ErrorBox extends StatelessWidget {
  final String message;
  const ErrorBox(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.errorContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.error.withValues(alpha: 0.25)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.error_outline, size: 20, color: cs.onErrorContainer),
        const SizedBox(width: 10),
        Expanded(child: Text(message, style: TextStyle(color: cs.onErrorContainer, fontWeight: FontWeight.w500))),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Recordly design kit (used by the splash, welcome, sign-in and home screens)
// ---------------------------------------------------------------------------

/// Dark-to-bright brand gradient built from the current colour scheme.
LinearGradient brandGradient(ColorScheme cs) => LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(cs.primary, Colors.black, 0.30)!,
        cs.primary,
        Color.lerp(cs.primary, Colors.white, 0.14)!,
      ],
      stops: const [0.0, 0.62, 1.0],
    );

/// The Recordly mark: the app icon on a white rounded tile.
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 88});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.1),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.26),
        boxShadow: const [
          BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 8)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.18),
        child: Image.asset('assets/icon/app_icon.png', fit: BoxFit.contain),
      ),
    );
  }
}

/// A gradient panel with a curved bottom edge. Put your header content in [child].
class CurvedHeader extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double curve;
  const CurvedHeader({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(24, 24, 24, 48),
    this.curve = 34,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ClipPath(
        clipper: _CurveClipper(curve),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(gradient: brandGradient(cs)),
          // The circles are placed against the real edges of the header (the padding only moves the content),
          // so they come out of the screen edges instead of floating.
          child: Stack(fit: StackFit.passthrough, children: [
            Positioned(right: -48, top: -56, child: _GlowCircle(190, Colors.white.withValues(alpha: 0.10))),
            Positioned(left: -64, bottom: -90, child: _GlowCircle(210, Colors.white.withValues(alpha: 0.07))),
            Positioned(right: 70, bottom: -26, child: _GlowCircle(70, Colors.white.withValues(alpha: 0.08))),
            Padding(padding: padding, child: child),
          ]),
        ),
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  final double size;
  final Color color;
  const _GlowCircle(this.size, this.color);

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(child: Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle)));
}

/// Fades a block in while sliding it up a little. [index] staggers a list so items arrive one after another.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final int index;
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final ms = 320 + (index > 8 ? 8 : index) * 55;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      builder: (context, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 14), child: c),
      ),
      child: child,
    );
  }
}

class _CurveClipper extends CustomClipper<Path> {
  final double curve;
  const _CurveClipper(this.curve);

  @override
  Path getClip(Size size) {
    final p = Path()..lineTo(0, size.height - curve);
    p.quadraticBezierTo(size.width / 2, size.height + curve * 0.4, size.width, size.height - curve);
    p.lineTo(size.width, 0);
    p.close();
    return p;
  }

  @override
  bool shouldReclip(covariant _CurveClipper old) => old.curve != curve;
}

/// Soft accent colours for tiles, so the home screen is not one flat colour.
const List<Color> kAccents = [
  Color(0xFF2F6BFF), // blue
  Color(0xFF12A150), // green
  Color(0xFFF08A00), // orange
  Color(0xFF7A3FE0), // purple
  Color(0xFF0E9AA7), // teal
  Color(0xFFE0457B), // pink
];

Color accentAt(int i) => kAccents[i % kAccents.length];

/// A solid, glossy colour tile with a white icon: the look of the module lists and the home grid.
class ColorTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const ColorTile(this.icon, {super.key, required this.color, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, Colors.white, 0.24)!, color, Color.lerp(color, Colors.black, 0.16)!],
          stops: const [0.0, 0.5, 1.0],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.32), blurRadius: 10, offset: const Offset(0, 4))],
      ),
      child: Icon(icon, color: Colors.white, size: size * 0.5),
    );
  }
}

/// The small rounded arrow at the end of a module row.
class ChevronPill extends StatelessWidget {
  const ChevronPill({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(color: c.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(11)),
      child: Icon(Icons.chevron_right, size: 20, color: c),
    );
  }
}

/// A round-cornered icon with a tinted background.
class AccentIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  const AccentIcon(this.icon, {super.key, required this.color, this.size = 44});

  @override
  Widget build(BuildContext context) {
    // The tile colours used to be a fixed palette; they now follow the school's own colour.
    // Status colours (red for sign out and so on) are not in that palette and stay as given.
    final c = kAccents.contains(color) ? Theme.of(context).colorScheme.primary : color;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c.withValues(alpha: 0.22), c.withValues(alpha: 0.08)],
        ),
        border: Border.all(color: c.withValues(alpha: 0.12)),
        borderRadius: BorderRadius.circular(size * 0.34),
      ),
      child: Icon(icon, color: c, size: size * 0.52),
    );
  }
}

/// A number with a label, for the dashboard summary cards.
class StatTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final VoidCallback? onTap;
  const StatTile({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            ColorTile(icon, color: color, size: 38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.labelMedium),
                  const SizedBox(height: 2),
                  Text(value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// A bold heading for a block of the home screen.
class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
      child: Text(text,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w800)),
    );
  }
}

