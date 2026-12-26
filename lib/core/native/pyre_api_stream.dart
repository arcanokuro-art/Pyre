import 'dart:async';
import 'dart:convert';

import '../bridge/api.dart' as bridge;
import 'pyre_native.dart';

/// Una conexión comienza al escucharla y siempre libera el trabajo nativo.
abstract final class PyreApiStream {
  static Stream<Map<String, dynamic>> start({
    required String id,
    required Map<String, dynamic> request,
    required String key,
  }) {
    late final StreamController<Map<String, dynamic>> controller;
    var started = false;
    var cancelled = false;
    Future<void> run() async {
      try {
        PyreNative.decodeResult(await bridge.startApiJson(
          id: id, request: jsonEncode(request), key: key,
        ));
        started = true;
        var cursor = 0;
        while (!cancelled) {
          final page = PyreNative.decodeResult(await bridge.pollApiJson(
            id: id, cursor: BigInt.from(cursor),
          )) as Map<String, dynamic>;
          cursor = (page['next'] as num).toInt();
          for (final event in (page['events'] as List).cast<Map<String, dynamic>>()) {
            if (cancelled) break;
            controller.add(event);
          }
          if (page['finished'] == true) break;
          await Future<void>.delayed(const Duration(milliseconds: 40));
        }
      } catch (error, stack) {
        if (!cancelled) controller.addError(error, stack);
      } finally {
        if (started) {
          try { await bridge.releaseApiJson(id: id); } catch (_) {}
        }
        if (!controller.isClosed) unawaited(controller.close());
      }
    }
    controller = StreamController<Map<String, dynamic>>(
      onListen: () => unawaited(run()),
      onCancel: () async {
        cancelled = true;
        if (started) {
          try { await bridge.cancelApiJson(id: id); } catch (_) {}
        }
      },
    );
    return controller.stream;
  }
}
