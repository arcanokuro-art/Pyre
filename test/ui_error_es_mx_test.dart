import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/services/chat_api.dart';
import 'package:pyre/services/ui_error_es_mx.dart';

void main() {
  group('Errores visibles en español de México', () {
    test('traduce errores técnicos sin exponer datos externos', () {
      expect(detalleErrorEsMx(TimeoutException('secret')), contains('tiempo de espera'));
      expect(detalleErrorEsMx(const SocketException('secret')), contains('conexión'));
      expect(detalleErrorEsMx(const FileSystemException('secret', '/private',
          OSError('permission denied', 13))), contains('denegó'));
      expect(detalleErrorEsMx(const FormatException('secret')), isNot(contains('secret')));
      expect(detalleErrorEsMx(Exception('secret')), isNot(contains('secret')));
    });
    test('conserva el estado HTTP sin mostrar la respuesta del proveedor', () {
      final message = mensajeApiEsMx(ChatApiError('secret', statusCode: 401));
      expect(message, contains('HTTP 401'));
      expect(message, isNot(contains('secret')));
      expect(mensajeApiEsMx('ChatApiError(429): secret'), contains('HTTP 429'));
    });
    test('distingue conexión, tiempo y límites de contexto', () {
      expect(mensajeApiEsMx(ChatApiError.offline()), contains('conexión'));
      expect(mensajeApiEsMx(ChatApiError.timeout()), contains('demasiado'));
      expect(mensajeApiEsMx(ChatApiError('context_length exceeded')), contains('contexto'));
    });
  });
}
