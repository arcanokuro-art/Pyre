import 'dart:convert';
import 'dart:typed_data';

import '../bridge/api.dart' as bridge;
import 'pyre_native.dart';

abstract final class PyreBundle {
  static Future<Uint8List> encodeBundle(Map<String, dynamic> profile,
      List<({String mime, Uint8List bytes})> media) async {
    final result = PyreNative.decodeResult(await bridge.exportBundleJson(
      document: jsonEncode({'profile': profile, 'media': [
        for (final item in media) {'mime': item.mime, 'data': base64Encode(item.bytes)},
      ]}),
    )) as Map<String, dynamic>;
    return base64Decode(result['data'] as String);
  }

  static Future<Map<String, dynamic>> decodeBundle(Uint8List bytes) async =>
      PyreNative.decodeResult(await bridge.importBundleJson(data: base64Encode(bytes)))
          as Map<String, dynamic>;
}
