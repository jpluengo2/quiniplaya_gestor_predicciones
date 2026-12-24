import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Comportamiento de scroll para Web (escritorio y móvil):
/// habilita arrastre con ratón, trackpad e interacción táctil.
class MyCustomScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => const {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad,
      };
}
