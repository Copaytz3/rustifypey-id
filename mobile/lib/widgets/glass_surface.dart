import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:rustify_mobile/theme/rustify_theme.dart';

/// Atmospheric Liquid Glass backdrop matching Rustify Desktop's ambient cover glow.
class RustifyBackdrop extends StatelessWidget {
  final RustifyThemeMode mode;
  final Widget child;

  const RustifyBackdrop({super.key, required this.mode, required this.child});

  @override
  Widget build(BuildContext context) {
    if (mode == RustifyThemeMode.spotify) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1F1F1F), Color(0xFF121212), Color(0xFF0A0A0A)],
          ),
        ),
        child: child,
      );
    }
    if (mode == RustifyThemeMode.appleMusic) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF26121A), Color(0xFF161618), Color(0xFF0E0E10)],
          ),
        ),
        child: child,
      );
    }
    // Default: Rustify Desktop Liquid Glass (deep indigo + warm amber + soft plum glow)
    return Container(
      decoration: const BoxDecoration(color: Color(0xFF12101A)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.85, -0.75),
                  radius: 1.15,
                  colors: [
                    const Color(0xFF3A2D5C).withValues(alpha: 0.55),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.9, -0.1),
                  radius: 1.05,
                  colors: [
                    const Color(0xFF7C4A2F).withValues(alpha: 0.42),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(-0.3, 0.95),
                  radius: 1.1,
                  colors: [
                    const Color(0xFF2E2348).withValues(alpha: 0.5),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Frosted Liquid Glass panel matching Rustify Desktop's `--blur: 28px`, `--radius: 20px`,
/// and specular edge light (`--edge-light: 1`).
class GlassPanel extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final double opacity;
  final double blur;
  final Color? tint;

  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = 20,
    this.padding,
    this.opacity = 0.08,
    this.blur = 22,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final baseColor = (tint ?? Colors.white).withValues(alpha: opacity);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: baseColor,
            borderRadius: radius,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.14),
              width: 0.9,
            ),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: opacity + 0.05),
                Colors.white.withValues(alpha: opacity * 0.5),
              ],
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Pill chip matching Rustify Desktop's `All / Music / Podcasts / Audiobooks` pills.
class GlassPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const GlassPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : Colors.white.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? Colors.white : Colors.white.withValues(alpha: 0.14),
            width: 0.9,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: selected ? const Color(0xFF12101A) : Colors.white.withValues(alpha: 0.9),
          ),
        ),
      ),
    );
  }
}
