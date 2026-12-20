import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/app_strings.dart';
import '../core/app_theme.dart';
import '../models/expense.dart';
import '../providers/budget_provider.dart';
import '../providers/expense_provider.dart';
import '../providers/gamification_provider.dart';
import '../providers/settings_provider.dart';
import '../services/miza_cloud_service.dart';
import '../services/receipt_scan_service.dart';

class AddExpenseScreen extends StatefulWidget {
  final String? initialDescription;
  final double? initialAmount;
  final String? initialCategory;
  final Expense? existingExpense;

  const AddExpenseScreen({
    super.key,
    this.initialDescription,
    this.initialAmount,
    this.initialCategory,
    this.existingExpense,
  });

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _picker = ImagePicker();

  String _category = expenseCategories.first;
  DateTime _selectedDate = DateTime.now();
  bool _isRecurring = false;
  bool _saving = false;
  bool _scanning = false;
  bool _categoryManuallyChosen = false;
  bool _programmaticNoteChange = false;
  String? _error;
  Timer? _aiClassifyDebounce;
  int _classifyRequestId = 0;
  List<ReceiptCategorySplit> _scannedSplits = const [];
  bool _splitByCategory = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingExpense;
    if (existing != null) {
      final settings = context.read<SettingsProvider>();
      _noteController.text = existing.description;
      _amountController.text =
          settings.convertFromMad(existing.amountMad).toStringAsFixed(2);
      if (expenseCategories.contains(existing.category)) {
        _category = existing.category;
      }
      _selectedDate = existing.date;
      _isRecurring = existing.isRecurring;
      _categoryManuallyChosen = true;
      _noteController.addListener(_onDescriptionChanged);
      return;
    }
    if (widget.initialDescription != null) {
      _noteController.text = widget.initialDescription!;
    }
    if (widget.initialAmount != null && widget.initialAmount! > 0) {
      final settings = context.read<SettingsProvider>();
      _amountController.text =
          settings.convertFromMad(widget.initialAmount!).toStringAsFixed(2);
    }
    if (widget.initialCategory != null &&
        expenseCategories.contains(widget.initialCategory)) {
      _category = widget.initialCategory!;
      _categoryManuallyChosen = true;
    } else if (_noteController.text.trim().isNotEmpty) {
      final settings = context.read<SettingsProvider>();
      final inferred = _inferCategoryFromText(_noteController.text, settings);
      if (inferred != null) {
        _category = inferred;
      }
      _scheduleAiCategoryClassification(_noteController.text);
    }

    _noteController.addListener(_onDescriptionChanged);
  }

  @override
  void dispose() {
    _aiClassifyDebounce?.cancel();
    _noteController.removeListener(_onDescriptionChanged);
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _scheduleAiCategoryClassification(String text) {
    _aiClassifyDebounce?.cancel();
    final trimmed = text.trim();
    if (trimmed.length < 3 || _categoryManuallyChosen) return;

    final settings = context.read<SettingsProvider>();
    if (settings.aiMode != 'online' || !MizaCloudService.isSignedIn) {
      final inferred = _inferCategoryFromText(trimmed, settings);
      if (inferred != null &&
          expenseCategories.contains(inferred) &&
          inferred != _category &&
          mounted) {
        setState(() => _category = inferred);
      }
      return;
    }

    _aiClassifyDebounce = Timer(const Duration(milliseconds: 650), () async {
      if (!mounted || _categoryManuallyChosen) return;
      final reqId = ++_classifyRequestId;
      final predicted = await MizaCloudService.classifyExpenseCategory(
        description: trimmed,
      );
      if (!mounted ||
          _categoryManuallyChosen ||
          reqId != _classifyRequestId ||
          predicted == null) {
        return;
      }
      final normalized = predicted.trim().toLowerCase();
      if (expenseCategories.contains(normalized) && normalized != _category) {
        setState(() => _category = normalized);
      }
    });
  }

  void _onDescriptionChanged() {
    if (_programmaticNoteChange || _categoryManuallyChosen) return;
    final text = _noteController.text.trim();
    if (text.isEmpty) {
      _aiClassifyDebounce?.cancel();
      return;
    }

    // 1. Instant local multilingual prediction
    final settings = context.read<SettingsProvider>();
    final inferred = _inferCategoryFromText(text, settings);
    if (inferred != null &&
        inferred != _category &&
        expenseCategories.contains(inferred)) {
      setState(() => _category = inferred);
    }

    // 2. Debounced Gemini semantic prediction for arbitrary descriptions
    _scheduleAiCategoryClassification(text);
  }

  String? _inferCategoryFromText(String rawText, SettingsProvider settings) {
    final rulesMap = {
      for (final r in settings.classificationRules)
        if (expenseCategories.contains(r.category)) r.keyword: r.category,
    };
    final parsed = ReceiptScanService.parseOcrText(
      rawText,
      customKeywordCategories: rulesMap,
    );
    if (parsed.category != null && expenseCategories.contains(parsed.category)) {
      return parsed.category;
    }

    // Offline multilingual fallback dictionary (EN / FR / AR / Darija)
    final q = rawText.toLowerCase();
    if (RegExp(r'(coffee|caf[eé]|tea|th[eé]|lunch|dinner|breakfast|petit.?d[eé]j|d[iî]ner|d[eé]jeuner|food|eat|grocer|course|march[eé]|supermarch[eé]|snack|sandwich|shawarma|sushi|kebab|glace|p[aâ]tisserie|أكل|قهوة|فطور|غداء|عشاء|مطعم)').hasMatch(q)) {
      return 'food';
    }
    if (RegExp(r'(taxi|tram|bus|train|oncf|uber|indrive|careem|car|fuel|essence|gasoil|parking|p[eé]age|flight|avion|billet|ticket|transport|trajet|نقل|طاكسي|قطار|حافلة)').hasMatch(q)) {
      return 'transport';
    }
    if (RegExp(r'(book|livre|cahier|stylo|pen|print|impression|photocopie|course|cours|tuition|school|uni|fac|ecole|[eé]cole|scolarit[eé]|formation|udemy|coursera|study|[eé]tude|كتاب|دراسة|جامعة|مدرسة)').hasMatch(q)) {
      return 'studies';
    }
    if (RegExp(r'(rent|loyer|wifi|internet|fibre|fiber|electric|[eé]lectricit[eé]|water|eau|bill|facture|recharge|forfait|phone|t[eé]l[eé]phone|meuble|home|maison|appartement|كراء|فاتورة|أنترنت|كهرباء|ماء)').hasMatch(q)) {
      return 'housing';
    }
    if (RegExp(r'(doctor|medical|m[eé]dical|m[eé]decin|dentist|dentiste|pharma|pharmacie|med|m[eé]dicament|ordonnance|hospital|h[oô]pital|clinique|labo|analyse|health|sant[eé]|lunettes|optique|طبيب|صيدلية|دواء|صحة)').hasMatch(q)) {
      return 'health';
    }
    if (RegExp(r'(movie|cinema|cin[eé]ma|netflix|spotify|game|jeu|gaming|gym|sport|foot|padel|piscine|concert|sortie|cafe.?jeux|voyage|hotel|h[oô]tel|loisir|leisure|سينما|رياضة|لعب|ترفيه)').hasMatch(q)) {
      return 'leisure';
    }
    return null;
  }

  String _currencyName(String code) => switch (code) {
        'USD' => 'US DOLLAR',
        'EUR' => 'EURO',
        _ => 'MOROCCAN DIRHAM',
      };

  IconData _catIcon(String category) => switch (category) {
        'food' => Icons.restaurant_rounded,
        'transport' => Icons.directions_bus_rounded,
        'studies' => Icons.menu_book_rounded,
        'housing' => Icons.home_rounded,
        'leisure' => Icons.movie_rounded,
        'health' => Icons.local_hospital_rounded,
        _ => Icons.receipt_long_rounded,
      };

  String _dateLabel(DateTime d, MizaStrings s) {
    final now = DateTime.now();
    final sameDay =
        d.year == now.year && d.month == now.month && d.day == now.day;
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    if (sameDay) return '${s.today}, $hh:$mm';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  double _convertReceiptAmount({
    required double rawAmount,
    required String detectedCurrency,
    required SettingsProvider settings,
  }) {
    final from = detectedCurrency.toUpperCase();
    final to = settings.currency.toUpperCase();
    if (from == to) return rawAmount;

    final double amountInMad = switch (from) {
      'MAD' => rawAmount,
      'USD' => rawAmount * 10.0,
      'EUR' => rawAmount * 10.8,
      _ => settings.convertToMad(rawAmount),
    };

    return to == 'MAD' ? amountInMad : settings.convertFromMad(amountInMad);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDate = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _selectedDate.hour,
        _selectedDate.minute,
      );
    });
  }

  Future<void> _showScanSheet(MizaStrings s) async {
    if (_scanning) return;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final card = dark ? MizaColors.darkCard : MizaColors.lightCard;
    final text = dark ? MizaColors.darkText : MizaColors.lightText;
    final muted = dark ? MizaColors.darkMuted : MizaColors.lightMuted;

    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.scanReceipt,
                style: TextStyle(
                  color: text,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                MizaCloudService.isSignedIn
                    ? (s.isFr
                        ? 'Extraction IA (Gemini Flash) du total, du commerçant et de la catégorie.'
                        : s.isAr
                            ? 'استخراج ذكي (Gemini Flash) للمبلغ والمتجر والفئة.'
                            : 'AI extraction (Gemini Flash) for total, merchant, and category.')
                    : (s.isFr
                        ? 'Extraction hors ligne du total, du commerçant et de la catégorie.'
                        : s.isAr
                            ? 'استخراج المبلغ والمتجر والفئة دون إنترنت.'
                            : 'Auto-extract total, merchant, and category offline.'),
                style: TextStyle(color: muted, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: Icon(Icons.photo_camera_outlined, color: text),
                title: Text(
                  s.takePhoto,
                  style: TextStyle(
                    color: text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: Icon(Icons.photo_library_outlined, color: text),
                title: Text(
                  s.chooseFromGallery,
                  style: TextStyle(
                    color: text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source != null) {
      await _scanReceipt(source, s);
    }
  }

  Future<void> _scanReceipt(ImageSource source, MizaStrings s) async {
    setState(() {
      _scanning = true;
      _error = null;
      _scannedSplits = const [];
      _splitByCategory = false;
    });

    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 90,
      );
      if (picked == null) return;

      final inputImage = InputImage.fromFilePath(picked.path);
      final recognized = await textRecognizer.processImage(inputImage);
      final rawText = recognized.text.trim();

      if (rawText.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.isFr
                  ? 'Aucun texte lisible trouvé. Essayez une photo plus nette.'
                  : s.isAr
                      ? 'لم يتم العثور على نص واضح. جرّب صورة أوضح.'
                      : 'No readable text found. Try a clearer photo.',
            ),
          ),
        );
        return;
      }

      if (!mounted) return;
      final settings = context.read<SettingsProvider>();

      // 1. Try cloud Gemini Flash receipt extraction first
      final aiResult = await MizaCloudService.scanReceiptWithAi(
        ocrText: rawText,
        defaultCurrency: settings.currency,
      );

      if (!mounted) return;

      final localParsed = _parseReceiptText(rawText, settings);
      String? merchant;
      double? rawAmount;
      String detectedCur = settings.currency.toUpperCase();
      String? category;
      DateTime? parsedDate;
      var usedCloudAi = false;
      var convertedSplits = <ReceiptCategorySplit>[];

      if (aiResult != null &&
          (aiResult.amount > 0 || aiResult.merchant.isNotEmpty)) {
        usedCloudAi = true;
        merchant = aiResult.merchant.isNotEmpty
            ? aiResult.merchant
            : localParsed.merchant;
        if (aiResult.amount > 0) {
          rawAmount = aiResult.amount;
          detectedCur = aiResult.currency.toUpperCase();
        } else {
          rawAmount = localParsed.amount;
          if (localParsed.currency != null) {
            detectedCur = localParsed.currency!.toUpperCase();
          }
        }
        if (expenseCategories.contains(aiResult.category) &&
            aiResult.category != 'other') {
          category = aiResult.category;
        } else {
          category = localParsed.category ??
              (merchant != null
                  ? _inferCategoryFromText(merchant, settings)
                  : null) ??
              aiResult.category;
        }
        if (aiResult.date.isNotEmpty) {
          final dt = DateTime.tryParse(aiResult.date);
          if (dt != null) {
            parsedDate = DateTime(
              dt.year,
              dt.month,
              dt.day,
              _selectedDate.hour,
              _selectedDate.minute,
            );
          }
        }
        if (widget.existingExpense == null && aiResult.splits.length >= 2) {
          convertedSplits = aiResult.splits
              .where((sp) => expenseCategories.contains(sp.category) && sp.amount > 0)
              .map(
                (sp) => ReceiptCategorySplit(
                  category: sp.category,
                  amount: double.parse(
                    _convertReceiptAmount(
                      rawAmount: sp.amount,
                      detectedCurrency: detectedCur,
                      settings: settings,
                    ).toStringAsFixed(2),
                  ),
                  label: sp.label,
                ),
              )
              .toList();
        }
      } else {
        merchant = localParsed.merchant;
        rawAmount = localParsed.amount;
        if (localParsed.currency != null) {
          detectedCur = localParsed.currency!.toUpperCase();
        }
        category = localParsed.category ??
            (merchant != null
                ? _inferCategoryFromText(merchant, settings)
                : null);
      }
      double? displayAmount;
      var wasConverted = false;
      if (rawAmount != null && rawAmount > 0) {
        displayAmount = _convertReceiptAmount(
          rawAmount: rawAmount,
          detectedCurrency: detectedCur,
          settings: settings,
        );
        wasConverted = detectedCur != settings.currency.toUpperCase();
      }

      setState(() {
        if (displayAmount != null && displayAmount > 0) {
          _amountController.text = displayAmount.toStringAsFixed(2);
        }
        if (merchant != null && merchant.isNotEmpty) {
          _programmaticNoteChange = true;
          _noteController.text = merchant;
          _programmaticNoteChange = false;
        }
        if (category != null && expenseCategories.contains(category)) {
          _category = category;
          _categoryManuallyChosen = false;
        }
        if (parsedDate != null) {
          _selectedDate = parsedDate;
        }
        _scannedSplits = convertedSplits.length >= 2 ? convertedSplits : const [];
        _splitByCategory = false;
      });
      final summaryParts = <String>[];
      if (merchant != null) summaryParts.add(merchant);
      if (displayAmount != null && displayAmount > 0) {
        if (wasConverted && rawAmount != null) {
          summaryParts.add(
            '${rawAmount.toStringAsFixed(2)} $detectedCur → ${displayAmount.toStringAsFixed(2)}${settings.currencySymbol}',
          );
        } else {
          summaryParts.add(
            '${displayAmount.toStringAsFixed(2)}${settings.currencySymbol}',
          );
        }
      }
      if (category != null) {
        summaryParts.add(s.categoryName(category));
      }

      final prefix = usedCloudAi
          ? (s.isFr ? 'IA Scanné' : s.isAr ? 'مسح ذكي' : 'AI Scanned')
          : (s.isFr ? 'Scanné' : s.isAr ? 'تم المسح' : 'Scanned');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            summaryParts.isEmpty
                ? (s.isFr
                    ? 'Reçu scanné — vérifiez les champs manuellement.'
                    : s.isAr
                        ? 'تم مسح الفاتورة — يرجى التحقق من الحقول يدويًا.'
                        : 'Receipt scanned — please verify fields manually.')
                : '$prefix: ${summaryParts.join(" · ")}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      final locale = context.read<SettingsProvider>().locale;
      final error = e.toString().toLowerCase();
      final permissionDenied = error.contains('permission') ||
          error.contains('denied') ||
          error.contains('not allowed') ||
          error.contains('camera') && error.contains('unavailable');
      final message = permissionDenied
          ? (locale == 'fr'
              ? 'Autorisez l’accès à la caméra ou à la galerie pour scanner un reçu.'
              : locale == 'ar'
                  ? 'اسمح بالوصول إلى الكاميرا أو المعرض لمسح الفاتورة.'
                  : 'Allow camera or gallery access to scan a receipt.')
          : (locale == 'fr'
              ? 'Impossible de scanner le reçu. Vous pouvez saisir les informations manuellement.'
              : locale == 'ar'
                  ? 'تعذر مسح الفاتورة. يمكنك إدخال المعلومات يدويًا.'
                  : 'Could not scan the receipt. You can enter the details manually.');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      await textRecognizer.close();
      if (mounted) setState(() => _scanning = false);
    }
  }

  _ParsedReceipt _parseReceiptText(String rawText, SettingsProvider settings) {
    final rulesMap = {
      for (final r in settings.classificationRules)
        if (expenseCategories.contains(r.category)) r.keyword: r.category,
    };
    final parsed = ReceiptScanService.parseOcrText(
      rawText,
      customKeywordCategories: rulesMap,
    );
    return _ParsedReceipt(
      merchant: parsed.merchant,
      amount: parsed.amountMad,
      currency: parsed.currency,
      category: parsed.category,
    );
  }

  Future<void> _save(MizaStrings s) async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);

    final settings = context.read<SettingsProvider>();
    final entered =
        double.tryParse(_amountController.text.trim().replaceAll(',', '.'));
    if (entered == null || entered <= 0) {
      setState(
        () => _error = s.isFr
            ? 'Entrez un montant valide supérieur à 0 ${settings.currency}.'
            : s.isAr
                ? 'أدخل مبلغًا صحيحًا أكبر من 0 ${settings.currency}.'
                : 'Enter a valid amount greater than 0 ${settings.currency}.',
      );
      return;
    }

    final amountMad = settings.convertToMad(entered);
    final budget = context.read<BudgetProvider>();
    final expenseProvider = context.read<ExpenseProvider>();
    final limit = budget.monthlyLimit;
    final otherExpenses = widget.existingExpense == null
        ? expenseProvider.expenses
        : expenseProvider.expenses
            .where((e) => e.id != widget.existingExpense!.id)
            .toList();
    final remaining = budget.remainingThisMonth(otherExpenses);

    if (limit <= 0) {
      setState(
        () => _error = s.isFr
            ? "Définissez d'abord un budget mensuel."
            : s.isAr
                ? 'حدّد الميزانية الشهرية أولًا.'
                : 'Set a monthly budget first before adding expenses.',
      );
      return;
    }
    if (amountMad > remaining) {
      setState(
        () => _error = s.isFr
            ? 'Dépasse le budget restant (${settings.formatFromMad(remaining, decimals: 2)}).'
            : s.isAr
                ? 'يتجاوز الميزانية المتبقية (${settings.formatFromMad(remaining, decimals: 2)}).'
                : 'Exceeds remaining budget (${settings.formatFromMad(remaining, decimals: 2)} left).',
      );
      return;
    }

    final note = _noteController.text.trim().isEmpty
        ? s.categoryName(_category)
        : _noteController.text.trim();

    setState(() => _saving = true);
    try {
      final existing = widget.existingExpense;
      if (existing != null) {
        await expenseProvider.updateExpense(
          Expense(
            id: existing.id,
            description: note,
            amountMad: amountMad,
            date: _selectedDate,
            category: _category,
            isRecurring: _isRecurring,
          ),
        );
      } else if (_splitByCategory && _scannedSplits.length >= 2) {
        final baseNote = _noteController.text.trim();
        final splitMads = _scannedSplits
            .map((sp) => double.parse(settings.convertToMad(sp.amount).toStringAsFixed(2)))
            .toList();
        final sumMads = splitMads.fold<double>(0.0, (a, b) => a + b);
        final diff = double.parse((amountMad - sumMads).toStringAsFixed(2));
        if (diff.abs() > 0 && splitMads.isNotEmpty) {
          var largestIdx = 0;
          for (var i = 1; i < splitMads.length; i++) {
            if (splitMads[i] > splitMads[largestIdx]) largestIdx = i;
          }
          final adjusted = double.parse((splitMads[largestIdx] + diff).toStringAsFixed(2));
          if (adjusted > 0) {
            splitMads[largestIdx] = adjusted;
          }
        }

        for (var i = 0; i < _scannedSplits.length; i++) {
          final sp = _scannedSplits[i];
          final spMad = splitMads[i];
          if (spMad <= 0) continue;
          final catTitle = s.categoryName(sp.category);
          final itemHint = sp.label.isNotEmpty ? sp.label : catTitle;
          final splitDesc = baseNote.isEmpty
              ? itemHint
              : '$baseNote ($itemHint)';
          await expenseProvider.addExpense(
            description: splitDesc,
            amountMad: spMad,
            category: sp.category,
            date: _selectedDate,
            isRecurring: _isRecurring,
          );
        }
        if (!mounted) return;
        await context.read<GamificationProvider>().awardXp(10);
      } else {
        await expenseProvider.addExpense(
          description: note,
          amountMad: amountMad,
          category: _category,
          date: _selectedDate,
          isRecurring: _isRecurring,
        );
        if (!mounted) return;
        await context.read<GamificationProvider>().awardXp(10);
      }      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Could not save expense: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = dark ? MizaColors.darkSurface : MizaColors.lightSurface;
    final card = dark ? MizaColors.darkCard : MizaColors.lightCard;
    final elevated = dark ? MizaColors.darkElevated : MizaColors.lightElevated;
    final outline = dark ? MizaColors.darkOutline : MizaColors.lightOutline;
    final text = dark ? MizaColors.darkText : MizaColors.lightText;
    final muted = dark ? MizaColors.darkMuted : MizaColors.lightMuted;

    final settings = context.watch<SettingsProvider>();
    final budget = context.watch<BudgetProvider>();
    final expenses = context.watch<ExpenseProvider>().expenses;
    final otherExpenses = widget.existingExpense == null
        ? expenses
        : expenses.where((e) => e.id != widget.existingExpense!.id).toList();
    final remaining = budget.remainingThisMonth(otherExpenses);
    final s = MizaStrings.of(context);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                children: [
                  Row(
                    children: [
                      _HeaderIconBtn(
                        icon: Icons.arrow_back_rounded,
                        bgColor: card,
                        borderColor: outline,
                        iconColor: text,
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Text(
                          widget.existingExpense != null
                              ? (s.isFr
                                  ? 'Modifier la d\u00e9pense'
                                  : s.isAr
                                      ? '\u062a\u0639\u062f\u064a\u0644 \u0627\u0644\u0645\u0635\u0631\u0648\u0641'
                                      : 'Edit Expense')
                              : s.addExpense,
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    color: text,
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ),
                      Material(
                        color: MizaColors.secondary,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _scanning ? null : () => _showScanSheet(s),
                          child: SizedBox(
                            width: 42,
                            height: 42,
                            child: Center(
                              child: _scanning
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: MizaColors.onSecondary,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.document_scanner_outlined,
                                      size: 20,
                                      color: MizaColors.onSecondary,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                    decoration: BoxDecoration(
                      color: MizaColors.primary,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              s.amount,
                              style: TextStyle(
                                color:
                                    MizaColors.onPrimary.withValues(alpha: 0.9),
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              _currencyName(settings.currency),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: MizaColors.onPrimary
                                        .withValues(alpha: 0.9),
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                  ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _amountController,
                                autofocus: true,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                cursorColor: MizaColors.onPrimary,
                                style: Theme.of(context)
                                    .textTheme
                                    .displaySmall
                                    ?.copyWith(
                                      color: MizaColors.onPrimary,
                                      fontSize: 34,
                                      fontWeight: FontWeight.w800,
                                    ),
                                decoration: InputDecoration(
                                  hintText: '0.00',
                                  hintStyle: TextStyle(
                                    color: MizaColors.onPrimary
                                        .withValues(alpha: 0.45),
                                  ),
                                  filled: false,
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              settings.currency,
                              style: const TextStyle(
                                color: MizaColors.onPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: outline),
                    ),
                    child: TextField(
                      controller: _noteController,
                      style: TextStyle(color: text, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: s.noteHint,
                        hintStyle: TextStyle(color: muted),
                        prefixIcon: Icon(Icons.edit_note_rounded, color: text),
                        filled: false,
                        border: InputBorder.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 14),

                  if (_scannedSplits.length >= 2) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: card,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: _splitByCategory
                              ? MizaColors.primary
                              : outline,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: MizaColors.primary.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.call_split_rounded,
                                  size: 18,
                                  color: MizaColors.primary,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      s.isFr
                                          ? 'Ticket multi-cat\u00e9gories d\u00e9tect\u00e9'
                                          : s.isAr
                                              ? '\u062a\u0645 \u0627\u0643\u062a\u0634\u0627\u0641 \u0641\u0626\u0627\u062a \u0645\u062a\u0639\u062f\u062f\u0629'
                                              : 'Multi-category receipt detected',
                                      style: TextStyle(
                                        color: text,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      s.isFr
                                          ? 'Diviser en ${_scannedSplits.length} d\u00e9penses par cat\u00e9gorie'
                                          : s.isAr
                                              ? '\u062a\u0642\u0633\u064a\u0645 \u0625\u0644\u0649 ${_scannedSplits.length} \u0645\u0635\u0627\u0631\u064a\u0641 \u062d\u0633\u0628 \u0627\u0644\u0641\u0626\u0629'
                                              : 'Split into ${_scannedSplits.length} category expenses',
                                      style: TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch.adaptive(
                                value: _splitByCategory,
                                activeTrackColor: MizaColors.primary,
                                onChanged: (val) {
                                  setState(() {
                                    _splitByCategory = val;
                                    if (val) {
                                      final sum = _scannedSplits.fold<double>(
                                        0.0,
                                        (acc, sp) => acc + sp.amount,
                                      );
                                      if (sum > 0) {
                                        _amountController.text =
                                            sum.toStringAsFixed(2);
                                      }
                                    }
                                  });
                                },
                              ),
                            ],
                          ),
                          if (_splitByCategory) ...[
                            const SizedBox(height: 12),
                            ..._scannedSplits.map((sp) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: elevated,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        _catIcon(sp.category),
                                        size: 18,
                                        color: MizaColors.primary,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              s.categoryName(sp.category),
                                              style: TextStyle(
                                                color: text,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            if (sp.label.isNotEmpty)
                                              Text(
                                                sp.label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  color: muted,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        '${sp.amount.toStringAsFixed(2)} ${settings.currency}',
                                        style: TextStyle(
                                          color: text,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  if (!_splitByCategory)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: card,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: outline),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              s.category,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(color: text),
                            ),
                            const Spacer(),
                            Text(
                              s.selectOne,
                              style: TextStyle(color: muted, fontSize: 12),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: expenseCategories.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            crossAxisSpacing: 10,
                            mainAxisSpacing: 10,
                            childAspectRatio: 1.15,
                          ),
                          itemBuilder: (context, index) {
                            final cat = expenseCategories[index];
                            final selected = cat == _category;
                            return InkWell(
                              onTap: () => setState(() {
                                _category = cat;
                                _categoryManuallyChosen = true;
                              }),
                              borderRadius: BorderRadius.circular(16),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 140),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? (dark
                                          ? Colors.white
                                          : MizaColors.dockBg)
                                      : elevated,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _catIcon(cat),
                                      size: 21,
                                      color: selected
                                          ? (dark
                                              ? MizaColors.lightText
                                              : Colors.white)
                                          : text,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      s.categoryName(cat),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? (dark
                                                ? MizaColors.lightText
                                                : Colors.white)
                                            : text,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  Row(
                    children: [
                      Expanded(
                        child: Material(
                          color: card,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(color: outline),
                          ),
                          child: InkWell(
                            onTap: _pickDate,
                            borderRadius: BorderRadius.circular(20),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        s.date,
                                        style: TextStyle(
                                          color: muted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      const Spacer(),
                                      Icon(
                                        Icons.calendar_today_outlined,
                                        size: 15,
                                        color: text,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _dateLabel(_selectedDate, s),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: text,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Material(
                          color: card,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color:
                                  _isRecurring ? MizaColors.primary : outline,
                            ),
                          ),
                          child: InkWell(
                            onTap: () =>
                                setState(() => _isRecurring = !_isRecurring),
                            borderRadius: BorderRadius.circular(20),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        s.isFr
                                            ? 'Répéter'
                                            : s.isAr
                                                ? 'تكرار'
                                                : 'Repeat',
                                        style: TextStyle(
                                          color: muted,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                      const Spacer(),
                                      Icon(
                                        Icons.repeat_rounded,
                                        size: 15,
                                        color: _isRecurring
                                            ? MizaColors.primary
                                            : text,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _isRecurring
                                        ? (s.isFr
                                            ? 'Mensuel'
                                            : s.isAr
                                                ? 'شهري'
                                                : 'Monthly')
                                        : (s.isFr
                                            ? 'Une fois'
                                            : s.isAr
                                                ? 'مرة واحدة'
                                                : 'One-time'),
                                    style: TextStyle(
                                      color: _isRecurring
                                          ? MizaColors.primary
                                          : text,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),
                  Center(
                    child: Text(
                      budget.monthlyLimit <= 0
                          ? (s.isFr
                              ? "Définissez d'abord un budget mensuel."
                              : s.isAr
                                  ? 'حدّد الميزانية الشهرية أولًا.'
                                  : 'Set a monthly budget first in Budgets & Goals.')
                          : '${s.isFr ? 'Disponible' : s.isAr ? 'المتاح' : 'Available'}: ${settings.formatFromMad(remaining < 0 ? 0 : remaining, decimals: 2)}',
                      style: TextStyle(
                        color: budget.monthlyLimit <= 0
                            ? MizaColors.error
                            : muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),

                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: MizaColors.error.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: MizaColors.error.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: MizaColors.error,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _saving ? null : () => _save(s),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: dark ? Colors.white : MizaColors.dockBg,
                    foregroundColor:
                        dark ? MizaColors.lightText : Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.2),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_rounded, size: 19),
                            const SizedBox(width: 8),
                            Text(
                              s.saveExpense,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ParsedReceipt {
  final String? merchant;
  final double? amount;
  final String? currency;
  final String? category;

  const _ParsedReceipt({
    this.merchant,
    this.amount,
    this.currency,
    this.category,
  });
}

class _HeaderIconBtn extends StatelessWidget {
  final IconData icon;
  final Color bgColor;
  final Color borderColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _HeaderIconBtn({
    required this.icon,
    required this.bgColor,
    required this.borderColor,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Material(
        color: bgColor,
        shape: CircleBorder(side: BorderSide(color: borderColor)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(icon, size: 20, color: iconColor),
          ),
        ),
      );
}