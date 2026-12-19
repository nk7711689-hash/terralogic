import 'dart:developer' as developer;

import 'package:flutter/material.dart';

import '../../core/terra_theme.dart';
import 'terra_auth_visuals.dart';

class TerraSplashScreen extends StatelessWidget {
  const TerraSplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TerraTheme.mist,
      body: SizedBox.expand(
        child: Image.asset(
          'assets/images/splash_screen.jpeg',
          fit: BoxFit.contain,
          alignment: Alignment.center,
          errorBuilder: (context, error, stackTrace) {
            developer.log(
              'Failed to load the TerraLogic splash artwork',
              name: 'TerraSplashScreen',
              error: error,
              stackTrace: stackTrace,
            );
            return const _SplashImageFallback();
          },
        ),
      ),
    );
  }
}

class _SplashImageFallback extends StatelessWidget {
  const _SplashImageFallback();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: TerraTheme.mist,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TerraLogoMark(size: 148),
            SizedBox(height: 22),
            Text(
              'تيرا لوجيك • TerraLogic',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: TerraTheme.forest,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 12),
            Text(
              'مستقبلك الزراعي بين يديك',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: TerraTheme.ink,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
