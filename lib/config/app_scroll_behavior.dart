import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Comportamiento de scroll adaptado a Windows Desktop:
/// habilita arrastre con ratón además de interacción táctil.
class MyCustomScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}
