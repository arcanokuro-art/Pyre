import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../bridge/api.dart' as bridge;
import '../bridge/frb_generated.dart';

class PyreNativeError implements Exception {
  final String code;
  final String message;
  const PyreNativeError(this.code, this.message);
  @override
  String toString() => message;
}

abstract final class PyreNative {
  static Future<void> initialize() async {
    await RustLib.init();
    if (bridge.coreVersion().isEmpty) {
      throw const PyreNativeError('nucleo', 'El núcleo de Pyre no respondió.');
    }
  }

  static dynamic decodeResult(String result) {
    final envelope = jsonDecode(result) as Map<String, dynamic>;
    if (envelope['ok'] != true) {
      final error = envelope['error'] as Map<String, dynamic>?;
      throw PyreNativeError(error?['code'] as String? ?? 'nucleo',
          error?['message'] as String? ?? 'No se pudo completar la operación.');
    }
    return envelope['data'];
  }

  static dynamic validateProfile(Map<String, dynamic> profile) =>
      decodeResult(bridge.validateProfileJson(document: jsonEncode(profile)));

  static Future<String> _databasePath() async {
    final directory = await getApplicationSupportDirectory();
    await directory.create(recursive: true);
    return '${directory.path}${Platform.pathSeparator}pyre_rebuild.sqlite3';
  }

  static Future<Map<String, dynamic>> saveProfile(
      Map<String, dynamic> profile, int expectedRevision) async {
    final result = await bridge.saveProfileJson(
      path: await _databasePath(),
      document: jsonEncode(profile),
      expectedRevision: BigInt.from(expectedRevision),
    );
    return decodeResult(result) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>?> loadProfile(String id) async {
    final result = await bridge.loadProfileJson(path: await _databasePath(), id: id);
    return decodeResult(result) as Map<String, dynamic>?;
  }
}
