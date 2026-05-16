import 'dart:ui';
import 'package:flutter/material.dart';

class GalaxyShaderPainter extends CustomPainter {
  final FragmentShader shader;
  final double time;
  final Offset offset;
  final double zoom;
  final double focusFactor;
  final Offset selectedPlanetPos;
  final double selectedPlanetId;
  final Color selectedPlanetColor;
  
  // Control Values
  final double coronaIntensity;
  final double starBrightness;
  final double lensingStrength;
  final double auroraIntensity;

  GalaxyShaderPainter({
    required this.shader,
    required this.time,
    required this.offset,
    required this.zoom,
    required this.focusFactor,
    required this.selectedPlanetPos,
    required this.selectedPlanetId,
    required this.selectedPlanetColor,
    required this.coronaIntensity,
    required this.starBrightness,
    required this.lensingStrength,
    required this.auroraIntensity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    shader.setFloat(0, size.width);
    shader.setFloat(1, size.height);
    shader.setFloat(2, time);
    shader.setFloat(3, offset.dx);
    shader.setFloat(4, offset.dy);
    shader.setFloat(5, zoom);
    shader.setFloat(6, focusFactor);
    shader.setFloat(7, selectedPlanetPos.dx);
    shader.setFloat(8, selectedPlanetPos.dy);
    shader.setFloat(9, selectedPlanetId);
    shader.setFloat(10, selectedPlanetColor.r);
    shader.setFloat(11, selectedPlanetColor.g);
    shader.setFloat(12, selectedPlanetColor.b);
    
    // Controls
    shader.setFloat(13, coronaIntensity);
    shader.setFloat(14, starBrightness);
    shader.setFloat(15, lensingStrength);
    shader.setFloat(16, auroraIntensity);

    final paint = Paint()..shader = shader;
    canvas.drawRect(Offset.zero & size, paint);
  }

  @override
  bool shouldRepaint(covariant GalaxyShaderPainter oldDelegate) {
    return oldDelegate.time != time ||
        oldDelegate.offset != offset ||
        oldDelegate.zoom != zoom ||
        oldDelegate.focusFactor != focusFactor ||
        oldDelegate.selectedPlanetId != selectedPlanetId ||
        oldDelegate.coronaIntensity != coronaIntensity ||
        oldDelegate.starBrightness != starBrightness ||
        oldDelegate.lensingStrength != lensingStrength ||
        oldDelegate.auroraIntensity != auroraIntensity;
  }
}
