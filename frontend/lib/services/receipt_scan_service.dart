import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

class ReceiptScanResult {
  const ReceiptScanResult({
    required this.text,
    this.amountMad,
    this.currency,
    this.merchant,
    this.category,
  });

  final String text;
  final double? amountMad;
  final String? currency;
  final String? merchant;
  final String? category;
}

class ReceiptScanService {
  final ImagePicker _picker = ImagePicker();

  static String? _detectCurrency(String rawText) {
    if (RegExp(r'(\$|usd\b|us\$)', caseSensitive: false).hasMatch(rawText)) {
      return 'USD';
    }
    if (RegExp(r'(€|eur\b)', caseSensitive: false).hasMatch(rawText)) {
      return 'EUR';
    }
    if (RegExp(r'(\bmad\b|\bdhs?\b)', caseSensitive: false).hasMatch(rawText)) {
      return 'MAD';
    }
    return null;
  }

  static ReceiptScanResult parseOcrText(
    String rawText, {
    Map<String, String> customKeywordCategories = const {},
  }) {
    final lines = rawText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    // 1. Merchant extraction
    String? merchant;
    final skipMerchant = RegExp(
      r'\b(ticket|recu|reçu|facture|date|heure|tel|tél|gsm|merci|bienvenue|welcome|ice|if|rc|cnss|patente|adresse|avenue|rue|bd|boulevard|caisse|order|commande|table|serveur|server|cashier|client|receipt|invoice|qty|qte|tva|ht|ttc)\b|#\d+',
      caseSensitive: false,
    );
    for (final line in lines.take(8)) {
      final cleaned = line
          .replaceAll(RegExp(r'^(ste|sté|sarl|sa|sas)\s+', caseSensitive: false), '')
          .trim();
      final hasLetters = RegExp(r'[A-Za-zÀ-ÿ]{3,}').hasMatch(cleaned);
      final mostlyDigits = RegExp(r'^[\d\s/\-:\.,]+$').hasMatch(cleaned);
      if (hasLetters && !mostlyDigits && !skipMerchant.hasMatch(cleaned)) {
        merchant = cleaned.length > 36 ? cleaned.substring(0, 36).trim() : cleaned;
        break;
      }
    }

    // 2. Total amount extraction
    final totalKeyword = RegExp(
      r'\b(net\s*[aà]\s*payer|[aà]\s*payer|total\s*ttc|grand\s*total|total|montant\s*d[uû]|somme)\b',
      caseSensitive: false,
    );
    final ignoreLineKeyword = RegExp(
      r'\b(rendu|monnaie|change|esp[eè]ces|cash|carte|tva|ice|rc|patente|t[eé]l|gsm|n°|num[eé]ro)\b',
      caseSensitive: false,
    );
    final numberPattern = RegExp(
      r'\d{1,3}(?:[\s\.,]\d{3})*(?:[\.,]\d{2})|\d+(?:[\.,]\d{2})',
    );

    double? parseCandidate(String token) {
      var cleaned = token.replaceAll(' ', '');
      final lastComma = cleaned.lastIndexOf(',');
      final lastDot = cleaned.lastIndexOf('.');
      if (lastComma > lastDot) {
        cleaned = cleaned.replaceAll('.', '').replaceAll(',', '.');
      } else if (lastDot > lastComma) {
        cleaned = cleaned.replaceAll(',', '');
      }
      final val = double.tryParse(cleaned);
      if (val == null || val <= 0 || val > 50000) return null;
      return val;
    }

    double? totalAmount;
    for (final line in lines.reversed) {
      if (!totalKeyword.hasMatch(line) || ignoreLineKeyword.hasMatch(line)) continue;
      double? lineMax;
      for (final m in numberPattern.allMatches(line)) {
        final v = parseCandidate(m.group(0)!);
        if (v != null && (lineMax == null || v > lineMax)) {
          lineMax = v;
        }
      }
      if (lineMax != null) {
        totalAmount = lineMax;
        break;
      }
    }

    if (totalAmount == null) {
      for (final line in lines) {
        if (ignoreLineKeyword.hasMatch(line)) continue;
        for (final m in numberPattern.allMatches(line)) {
          final rawToken = m.group(0)!;
          if (!rawToken.contains(',') && !rawToken.contains('.')) continue;
          final v = parseCandidate(rawToken);
          if (v != null && (totalAmount == null || v > totalAmount)) {
            totalAmount = v;
          }
        }
      }
    }

    // 3. Category classification
    final lowerFull = rawText.toLowerCase();
    String? detectedCategory;

    for (final entry in customKeywordCategories.entries) {
      if (lowerFull.contains(entry.key.toLowerCase())) {
        detectedCategory = entry.value;
        break;
      }
    }

    detectedCategory ??= _guessCategoryFromText(lowerFull);

    return ReceiptScanResult(
      text: rawText,
      amountMad: totalAmount,
      currency: _detectCurrency(rawText),
      merchant: merchant,
      category: detectedCategory,
    );
  }

  static String? _guessCategoryFromText(String lower) {
    if (RegExp(r'(marjane|carrefour|bim|acima|atacadao|kazyon|caf[eé]|restaurant|tacos|pizza|burger|mcdonald|kfc|boulangerie|patisserie|snack|menu|repas|boisson|eau|lait)').hasMatch(lower)) {
      return 'food';
    }
    if (RegExp(r'(oncf|ctm|supratours|taxi|tramway|bus|indrive|careem|afriquia|shell|totalenergies|winxo|station|gasoil|essence|autoroute|adm)').hasMatch(lower)) {
      return 'transport';
    }
    if (RegExp(r'(iam|maroc\s*telecom|inwi|orange|lydec|redal|amendis|radeema|onee|loyer|facture|internet|fibre)').hasMatch(lower)) {
      return 'housing';
    }
    if (RegExp(r'(pharmacie|parapharmacie|clinique|m[eé]decin|docteur|laboratoire|analyse|ordonnance|sant[eé])').hasMatch(lower)) {
      return 'health';
    }
    if (RegExp(r'(librairie|papeterie|impression|photocopie|livre|cahier|universit[eé]|[eé]cole)').hasMatch(lower)) {
      return 'studies';
    }
    if (RegExp(r'(cin[eé]ma|megarama|gym|fitness|sport|th[eé][aâ]tre|parc)').hasMatch(lower)) {
      return 'leisure';
    }
    return null;
  }

  Future<ReceiptScanResult?> scan({ImageSource source = ImageSource.camera}) async {
    final image = await _picker.pickImage(source: source, imageQuality: 90);
    if (image == null) return null;
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(InputImage.fromFilePath(image.path));
      return parseOcrText(recognized.text);
    } finally {
      await recognizer.close();
    }
  }
}