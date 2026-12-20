import 'package:flutter_test/flutter_test.dart';
import 'package:smartexpense_ai/models/category_rule.dart';
import 'package:smartexpense_ai/services/ai_assistant_service.dart';

void main() {
  group('Nour local classifier', () {
    final ai = AiAssistantService();

    test('recognizes Moroccan student transport keywords', () {
      final result = ai.classifyLocal('Taxi vers ENIAD 25 MAD', const []);
      expect(result.category, 'transport');
      expect(result.matchedKeyword, 'taxi');
      expect(result.isSimulated, isTrue);
    });

    test('normalizes French accents', () {
      final result = ai.classifyLocal('Café après les cours', const []);
      expect(result.category, 'food');
    });

    test('custom rules have priority over default rules', () {
      final result = ai.classifyLocal('Taxi vers ENIAD', const [CategoryRule(keyword: 'taxi', category: 'studies')]);
      expect(result.category, 'studies');
    });

    test('returns other when no keyword matches', () {
      final result = ai.classifyLocal('Unexpected purchase', const []);
      expect(result.category, 'other');
    });
  });
}
