import '../bridge/frb_generated.dart';

/// Inicializa el puente generado antes de utilizar el núcleo nativo.
abstract final class PyreNative {
  static Future<void> initialize() async {
    await RustLib.init();
  }
}
