import 'dart:convert';

import '../bridge/api.dart' as bridge;
import 'pyre_native.dart';

/// Todas las operaciones se ejecutan bajo una petición explícita de la interfaz.
/// La planificación devuelve propuestas. Solo confirmar escribe en SQLite.
abstract final class PyreSimulation {
  static Map<String, dynamic> _object(String result) =>
      PyreNative.decodeResult(result) as Map<String, dynamic>;

  static Future<Map<String, dynamic>> create(String path, Map<String, dynamic> snapshot) async =>
      _object(await bridge.createSimulationJson(path: path, snapshot: jsonEncode(snapshot)));

  static Future<Map<String, dynamic>?> load(String path, String storyId, String branchId) async =>
      PyreNative.decodeResult(await bridge.loadSimulationJson(
        path: path, storyId: storyId, branchId: branchId,
      )) as Map<String, dynamic>?;

  static Future<Map<String, dynamic>> schedule(
      Map<String, dynamic> snapshot, Map<String, dynamic> request) async =>
      _object(await bridge.scheduleSimulationJson(
        snapshot: jsonEncode(snapshot), request: jsonEncode(request),
      ));

  static Future<Map<String, dynamic>> confirm(String path, Map<String, dynamic> proposal) async =>
      _object(await bridge.applySimulationJson(path: path, proposal: jsonEncode(proposal)));
}
