import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/services/inference/json_schema_grammar_engine.dart';

void main() {
  const engine = JsonSchemaGrammarEngine.instance;

  group('JsonSchemaGrammarEngine', () {
    test('parseModelOutput parses valid minified JSON array', () {
      const raw = '[{"item":"chicken breast","estimated_grams":200}]';
      final items = engine.parseModelOutput(raw);

      expect(items, hasLength(1));
      expect(items.first['item'], 'chicken breast');
      expect(items.first['estimated_grams'], 200);
    });

    test('parseModelOutput strips markdown fences and chatter', () {
      const raw = '''
Here is the JSON:
```json
[{"item":"banana","estimated_grams":120}]
```
''';
      final items = engine.parseModelOutput(raw);

      expect(items, hasLength(1));
      expect(items.first['item'], 'banana');
    });

    test('parseModelOutput returns empty list for malformed payload', () {
      final items = engine.parseModelOutput('not json at all');
      expect(items, isEmpty);
    });

    test('parseModelOutput accepts explicit empty array', () {
      final items = engine.parseModelOutput('[]');
      expect(items, isEmpty);
    });

    test('foodSchemaGbnfRule contains root array object definitions', () {
      final gbnf = engine.foodSchemaGbnfRule;
      expect(gbnf, contains('root'));
      expect(gbnf, contains('item'));
      expect(gbnf, contains('estimated_grams'));
    });

    test('buildResponseSchema defines strict food list layout', () {
      final schema = JsonSchemaGrammarEngine.buildResponseSchema();
      expect(schema['type'], 'json_schema');

      final inner = schema['json_schema'] as Map<String, dynamic>;
      expect(inner['strict'], isTrue);

      final root = inner['schema'] as Map<String, dynamic>;
      expect(root['type'], 'array');
    });
  });
}
