import 'dart:convert';
import 'dart:developer' as developer;

/// Manages GBNF grammars, JSON Schema descriptors, and safe VLM output parsing.
class JsonSchemaGrammarEngine {
  const JsonSchemaGrammarEngine();

  static const JsonSchemaGrammarEngine instance = JsonSchemaGrammarEngine();

  static const String _logName = 'JsonSchemaGrammarEngine';

  /// Canonical shape enforced across grammar, schema, and parser validation.
  static const String expectedFoodListShape =
      '[{"item":"string","estimated_grams":number}]';

  /// Required object keys for each detected food row.
  static const Set<String> requiredObjectKeys = {
    'item',
    'estimated_grams',
  };

  /// Strict JSON Schema pattern descriptor for documentation / validators.
  static const Map<String, dynamic> validationPattern = {
    'type': 'array',
    'items': {
      'type': 'object',
      'required': ['item', 'estimated_grams'],
      'additionalProperties': false,
      'properties': {
        'item': {
          'type': 'string',
          'minLength': 1,
          'pattern': r'^[A-Za-z0-9 _\-\.]+$',
        },
        'estimated_grams': {
          'type': 'number',
          'minimum': 0,
        },
      },
    },
  };

  static final RegExp _markdownFence =
      RegExp(r'^```(?:json)?\s*|\s*```$', multiLine: true);

  /// GGML BNF grammar (GBNF) constraining VLM output to the food list schema.
  String get foodSchemaGbnfRule => _foodListGbnf;

  /// Structured output configuration for llama.cpp / llamadart JSON-schema mode.
  static Map<String, dynamic> buildResponseSchema() {
    return {
      'type': 'json_schema',
      'json_schema': {
        'name': 'food_detection_list',
        'strict': true,
        'schema': {
          'type': 'array',
          'items': {
            'type': 'object',
            'additionalProperties': false,
            'required': ['item', 'estimated_grams'],
            'properties': {
              'item': {
                'type': 'string',
                'description': 'Lowercase or mixed-case food name.',
                'pattern': r'^[A-Za-z0-9 _\-\.]+$',
              },
              'estimated_grams': {
                'type': 'number',
                'description': 'Estimated portion weight in grams.',
                'minimum': 0,
              },
            },
          },
        },
      },
    };
  }

  /// Flat JSON Schema object for bindings that accept a raw schema map.
  static Map<String, dynamic> buildFlatJsonSchema() {
    final wrapper = buildResponseSchema();
    return Map<String, dynamic>.from(
      wrapper['json_schema'] as Map<String, dynamic>,
    )['schema'] as Map<String, dynamic>;
  }

  /// Parses [rawText], stripping markdown / chatter; returns [] on malformed data.
  List<Map<String, dynamic>> parseModelOutput(String rawText) {
    if (rawText.trim().isEmpty) {
      _warn('Model output was empty.');
      return const [];
    }

    final payload = _extractJsonArrayPayload(rawText);
    if (payload == null) {
      _warn('Unable to locate JSON array in model output.');
      return const [];
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(payload);
    } on FormatException catch (error) {
      _warn('jsonDecode failed: $error');
      return const [];
    }

    if (decoded is! List) {
      _warn('Root value must be a JSON array.');
      return const [];
    }

    final results = <Map<String, dynamic>>[];
    for (var index = 0; index < decoded.length; index++) {
      final entry = decoded[index];
      final normalized = _validateEntry(entry, index);
      if (normalized != null) {
        results.add(normalized);
      }
    }

    return results;
  }

  Map<String, dynamic>? _validateEntry(Object? entry, int index) {
    if (entry is! Map) {
      _warn('Element $index is not a JSON object.');
      return null;
    }

    final map = Map<String, dynamic>.from(entry);
    if (map.length != requiredObjectKeys.length ||
        !requiredObjectKeys.every(map.containsKey)) {
      _warn(
        'Element $index must contain exactly ${requiredObjectKeys.join(', ')}.',
      );
      return null;
    }

    final item = map['item'];
    final grams = map['estimated_grams'];

    if (item is! String || item.trim().isEmpty) {
      _warn('Element $index has an invalid "item" string.');
      return null;
    }

    if (grams is! num || grams.isNegative || grams.isNaN) {
      _warn('Element $index has an invalid "estimated_grams" number.');
      return null;
    }

    if (!_itemMatchesPattern(item.trim())) {
      _warn('Element $index "item" failed alphanumeric pattern validation.');
      return null;
    }

    return {
      'item': item.trim().toLowerCase(),
      'estimated_grams': grams,
    };
  }

  bool _itemMatchesPattern(String item) {
    return RegExp(r'^[A-Za-z0-9 _\-\.]+$').hasMatch(item);
  }

  String? _extractJsonArrayPayload(String raw) {
    var trimmed = raw.trim();
    trimmed = trimmed.replaceAll(_markdownFence, '').trim();

    final arrayStart = trimmed.indexOf('[');
    final arrayEnd = trimmed.lastIndexOf(']');
    if (arrayStart == -1 || arrayEnd == -1 || arrayEnd < arrayStart) {
      return null;
    }

    return trimmed.substring(arrayStart, arrayEnd + 1);
  }

  void _warn(String message) {
    developer.log(message, name: _logName, level: 900);
  }

  static const String _foodListGbnf = r'''
root           ::= ws array ws
array          ::= "[" ws ( object ( ws "," ws object )* )? ws "]"
object         ::= "{" ws "\"item\"" ws ":" ws item-string ws "," ws "\"estimated_grams\"" ws ":" ws number ws "}"
item-string    ::= "\"" item-char* "\""
item-char      ::= [a-zA-Z0-9 ] | "-" | "_" | "."
number         ::= "-"? int frac? exp?
int            ::= "0" | [1-9] [0-9]*
frac           ::= "." [0-9]+
exp            ::= [eE] [+-]? [0-9]+
ws             ::= [ \t\n]*
''';
}
