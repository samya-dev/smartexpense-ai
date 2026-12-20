import 'dart:convert';
import 'package:http/http.dart' as http;
import '../data/default_category_rules.dart';
import '../models/category_rule.dart';

class ClassificationResult {
  final String category;
  final String? matchedKeyword;
  final double confidence;
  final bool isSimulated;
  const ClassificationResult({required this.category, this.matchedKeyword, required this.confidence, required this.isSimulated});
}

class NourReply {
  final String reply;
  final bool isSimulated;
  const NourReply({required this.reply, required this.isSimulated});
}

class AiAssistantService {
  AiAssistantService({http.Client? client})
      : _client = client ?? http.Client(),
        _baseUrl = const String.fromEnvironment('API_BASE_URL', defaultValue: 'http://10.0.2.2:8000/api/v1');

  final http.Client _client;
  final String _baseUrl;

  static const _categories = <String>[
    'food',
    'transport',
    'studies',
    'housing',
    'leisure',
    'health',
    'other',
  ];

  static String normalizeCategory(Object? value) {
    final category = (value ?? '').toString().trim().toLowerCase();
    return _categories.contains(category) ? category : 'other';
  }

  String _normalize(String input) {
    const accents = 'àáâäãåèéêëìíîïòóôöõùúûüçñ';
    const plain =   'aaaaaaeeeeiiiiooooouuuucn';
    var value = input.toLowerCase();
    for (var i = 0; i < accents.length; i++) {
      value = value.replaceAll(accents[i], plain[i]);
    }
    return value
        .replaceAll(RegExp(r'[^a-z0-9\u0600-\u06FF]+'), ' ')
        .trim();
  }

  ClassificationResult classifyLocal(String description, List<CategoryRule> customRules) {
    final normalized = ' ${_normalize(description)} ';
    for (final rule in [...customRules, ...defaultCategoryRules]) {
      final keyword = _normalize(rule.keyword);
      if (keyword.isNotEmpty && normalized.contains(' $keyword ')) {
        return ClassificationResult(category: normalizeCategory(rule.category), matchedKeyword: rule.keyword, confidence: 0.99, isSimulated: true);
      }
    }
    const defaults = <String, List<String>>{
      'transport': ['taxi', 'bus', 'tram', 'train', 'carburant', 'parking'],
      'food': ['tacos', 'cafe', 'restaurant', 'resto', 'snack', 'epicerie', 'courses'],
      'studies': ['livre', 'livres', 'polycopie', 'eniad', 'impression', 'photocopie', 'cours', 'universite', 'scolarite'],
      'housing': ['loyer', 'internet', 'fiber', 'electricite', 'eau', 'kra', 'kraa', 'كراء'],
      'leisure': ['cinema', 'cine', 'jeu', 'sortie'],
      'health': [
        'medical',
        'medecin',
        'medicament',
        'pharmacie',
        'doctor',
        'hospital',
        'clinique',
        'ordonnance',
        'sante',
        'طبيب',
        'صيدلية',
        'دواء',
      ],
    };
    for (final entry in defaults.entries) {
      for (final keyword in entry.value) {
        if (normalized.contains(' $keyword ')) {
          return ClassificationResult(category: entry.key, matchedKeyword: keyword, confidence: 0.91, isSimulated: true);
        }
      }
    }
    return const ClassificationResult(category: 'other', confidence: 0.45, isSimulated: true);
  }

  Future<ClassificationResult> classify({
    required String description,
    required List<CategoryRule> customRules,
    required bool onlineMode,
    String? token,
  }) async {
    if (onlineMode && token != null && token.isNotEmpty) {
      try {
        final response = await _client.post(
          Uri.parse('$_baseUrl/ai/classify'),
          headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
          body: jsonEncode({
            'description': description,
            'rules': customRules.map((rule) => {'keyword': rule.keyword, 'category': rule.category}).toList(),
          }),
        ).timeout(const Duration(seconds: 8));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          return ClassificationResult(
            category: normalizeCategory(data['category']),
            matchedKeyword: data['matched_keyword'] as String?,
            confidence: (data['confidence'] as num).toDouble(),
            isSimulated: data['is_simulated'] as bool? ?? true,
          );
        }
      } catch (_) {
        // Explicitly fall back to the local rule engine when the API is unavailable.
      }
    }
    return classifyLocal(description, customRules);
  }

  Future<NourReply> chat({
    required String message,
    required Map<String, double> summary,
    required bool onlineMode,
    String? token,
  }) async {
    if (onlineMode && token != null && token.isNotEmpty) {
      try {
        final response = await _client.post(
          Uri.parse('$_baseUrl/ai/chat'),
          headers: {'Content-Type': 'application/json', 'Authorization': 'Bearer $token'},
          body: jsonEncode({'message': message, 'summary': summary}),
        ).timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          return NourReply(reply: data['reply'] as String, isSimulated: data['is_simulated'] as bool? ?? true);
        }
      } catch (_) {}
    }
    final normalized = _normalize(message);
    if (normalized.contains('food') || normalized.contains('repas') || normalized.contains('manger')) {
      final total = summary['food'] ?? 0;
      return NourReply(reply: 'Tes dépenses Food totalisent ${total.toStringAsFixed(2)} MAD dans cette période.', isSimulated: true);
    }
    if (normalized.contains('reste') || normalized.contains('remaining') || normalized.contains('budget') || normalized.contains('bqa')) {
      final spent = summary['total_spent'] ?? 0;
      final limit = summary['budget_limit'] ?? 0;
      if (limit <= 0) return const NourReply(reply: 'Définis ton budget mensuel pour calculer ce qu’il te reste.', isSimulated: true);
      return NourReply(reply: 'Tu as dépensé ${spent.toStringAsFixed(2)} MAD sur ${limit.toStringAsFixed(2)} MAD. Il te reste ${(limit - spent).clamp(0, double.infinity).toDouble().toStringAsFixed(2)} MAD.', isSimulated: true);
    }
    final result = classifyLocal(message, const []);
    if (result.matchedKeyword != null) {
      return NourReply(reply: 'Je classerais cette dépense dans ${result.category} grâce au mot « ${result.matchedKeyword} ».', isSimulated: true);
    }
    return const NourReply(reply: 'Je suis en simulation locale. Essaie « Taxi 25 MAD », « Chhal bqa liya ? » ou demande le total d’une catégorie.', isSimulated: true);
  }
}
