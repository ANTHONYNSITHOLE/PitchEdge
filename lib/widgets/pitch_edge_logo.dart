import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

class PitchEdgeLogo extends StatelessWidget {
  final double scale;

  const PitchEdgeLogo({super.key, this.scale = 1.0});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 60 * scale,
      height: 60 * scale,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [
            Color(0xFF0EA5E9), // Light Sky Blue
            Color(0xFF0284C7), // Deep Sky Blue
            Color(0xFF0F172A), // Dark Slate (Space vibe)
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.4, 1.0],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.4),
            blurRadius: 15 * scale,
            spreadRadius: 2 * scale,
            offset: Offset(0, 4 * scale),
          ),
        ],
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.2),
          width: 1.5 * scale,
        ),
      ),
      child: Center(
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Geometric "Edge" Ring (The orbit)
            Transform.rotate(
              angle: -0.785, // 45 degrees
              child: Container(
                width: 36 * scale,
                height: 36 * scale,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.5),
                    width: 1.0 * scale,
                  ),
                ),
              ),
            ),
            // The "PE" Monogram
            Text(
              'PE',
              style: TextStyle(
                fontSize: 22 * scale,
                fontWeight: FontWeight.w900,
                color: Colors.white,
                letterSpacing: -1.0,
                shadows: [
                  Shadow(
                    color: AppColors.primary.withValues(alpha: 0.5),
                    blurRadius: 5 * scale,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
