import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'chat_api.dart';

/// Describe errores técnicos para la interfaz sin mostrar mensajes externos
/// que pueden contener rutas, credenciales o texto en otro idioma.
String detalleErrorEsMx(Object? error) {
  if (error is ChatApiError) return mensajeApiEsMx(error);
  if (error is TimeoutException) {
    return 'Se agotó el tiempo de espera. Inténtalo de nuevo.';
  }
  if (error is SocketException || error is HttpException ||
      error is HandshakeException) {
    return 'No se pudo establecer o mantener la conexión. Revisa la red.';
  }
  if (error is FileSystemException) {
    switch (error.osError?.errorCode) {
      case 2:
        return 'No se encontró el archivo o la carpeta.';
      case 13:
      case 1:
        return 'El sistema denegó el acceso al archivo o la carpeta.';
      case 28:
        return 'No hay espacio suficiente en el dispositivo.';
      default:
        return 'No se pudo acceder al archivo o la carpeta.';
    }
  }
  if (error is FormatException) {
    return 'El formato de los datos no es válido.';
  }
  if (error is PlatformException) {
    return 'El sistema no pudo completar la operación.';
  }
  return 'No se pudo completar la operación. Inténtalo de nuevo.';
}

/// Conserva el código HTTP y la categoría, sin insertar respuestas del
/// proveedor en la interfaz. También acepta el formato de errores heredado.
String mensajeApiEsMx(Object? error) {
  final raw = error is ChatApiError ? error.message : error.toString();
  final status = error is ChatApiError
      ? error.statusCode
      : int.tryParse(RegExp(r'ChatApiError\((\d+)\)').firstMatch(raw)?.group(1) ?? '');
  if (error is ChatApiError) {
    if (error.kind == ChatApiErrorKind.offline) {
      return 'No hay conexión. Revisa la red y vuelve a intentarlo.';
    }
    if (error.kind == ChatApiErrorKind.timeout) {
      return 'El proveedor tardó demasiado en responder. Reintenta.';
    }
  }
  final lower = raw.toLowerCase();
  if (lower.contains('context_length') || lower.contains('context window') ||
      lower.contains('maximum context') || lower.contains('too many tokens')) {
    return 'La solicitud supera el límite de contexto del modelo. Reduce el contexto y reintenta.';
  }
  if (lower.contains('insufficient_quota') || lower.contains('insufficient credits') ||
      lower.contains('credit balance')) {
    return 'El proveedor indica que no hay saldo suficiente. Revisa tu cuenta.';
  }
  switch (status) {
    case 401:
    case 403:
      return 'El proveedor rechazó el acceso (HTTP $status). Revisa la clave API y los permisos.';
    case 404:
      return 'No se encontró el recurso (HTTP 404). Revisa la URL y el modelo.';
    case 429:
      return 'El proveedor limitó las solicitudes (HTTP 429). Espera un momento y reintenta.';
    default:
      return status == null
          ? 'No se pudo completar la solicitud al proveedor. Revisa la conexión y la configuración.'
          : 'El proveedor no pudo completar la solicitud (HTTP $status). Revisa la configuración y reintenta.';
  }
}
