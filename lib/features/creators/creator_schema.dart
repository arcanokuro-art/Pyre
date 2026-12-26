import 'dart:convert';

import 'package:flutter/services.dart';

enum CreatorKind { charHombre, charMujer, userHombre, userMujer }

extension CreatorKindKey on CreatorKind {
  String get key => switch (this) {
    CreatorKind.charHombre => 'char_hombre',
    CreatorKind.charMujer => 'char_mujer',
    CreatorKind.userHombre => 'user_hombre',
    CreatorKind.userMujer => 'user_mujer',
  };
}

typedef JsonMap = Map<String, dynamic>;

class CreatorSchema {
  final List<JsonMap> sections;
  final Map<String, dynamic> hairStyles;

  const CreatorSchema(this.sections, this.hairStyles);

  static Future<CreatorSchema> load(CreatorKind kind) async {
    final root = jsonDecode(await rootBundle.loadString('assets/rebuild/creadores.json')) as JsonMap;
    final data = root[kind.key] as JsonMap;
    return CreatorSchema(
      (data['sections'] as List).cast<JsonMap>(),
      data['hairStyles'] as JsonMap,
    );
  }
}

dynamic readPath(JsonMap data, String path) {
  dynamic node = data;
  for (final part in path.split('.')) {
    if (node is! Map) return null;
    node = node[part];
  }
  return node;
}

void writePath(JsonMap data, String path, dynamic value) {
  final parts = path.split('.');
  var node = data;
  for (final part in parts.take(parts.length - 1)) {
    final next = node[part];
    if (next is! JsonMap) node[part] = <String, dynamic>{};
    node = node[part] as JsonMap;
  }
  node[parts.last] = value;
}

bool fieldVisible(JsonMap field, JsonMap data) {
  for (final condition in (field['conditions'] as List).cast<JsonMap>()) {
    if (!(condition['values'] as List).contains(readPath(data, condition['key'] as String))) {
      return false;
    }
  }
  return true;
}
