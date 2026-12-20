import 'dart:io';
import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/expense.dart';
import '../providers/settings_provider.dart';
import 'app_notification_log.dart';

class CsvExportService {
  CsvExportService._();

  static Future<void> exportExpenses({
    required List<Expense> expenses,
    required SettingsProvider settings,
  }) async {
    final activeCurrency = settings.currency;
    final rows = <List<dynamic>>[
      [
        'Date',
        'Category',
        'Description',
        'Amount ($activeCurrency)',
        'Amount (MAD)',
      ],
      ...expenses.map((e) {
        final dateStr =
            '${e.date.year}-${e.date.month.toString().padLeft(2, '0')}-${e.date.day.toString().padLeft(2, '0')} '
            '${e.date.hour.toString().padLeft(2, '0')}:${e.date.minute.toString().padLeft(2, '0')}';
        final converted = settings.convertFromMad(e.amountMad);
        return [
          dateStr,
          e.category,
          e.description,
          converted.toStringAsFixed(2),
          e.amountMad.toStringAsFixed(2),
        ];
      }),
    ];

    final csvContent = const ListToCsvConverter().convert(rows);
    final dir = await getTemporaryDirectory();
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    final file = File('${dir.path}/miza_expenses_$stamp.csv');
    await file.writeAsString(csvContent, flush: true);
    await MizaNotificationLog.record(
      userId: settings.currentUserId,
      id: 'csv_export_$stamp',
      title: settings.locale == 'fr'
          ? 'Export CSV prêt'
          : settings.locale == 'ar'
              ? 'ملف CSV جاهز'
              : 'CSV Export Ready',
      body: settings.locale == 'fr'
          ? 'Votre rapport de dépenses (miza_expenses_$stamp.csv) a été exporté.'
          : settings.locale == 'ar'
              ? 'تم تصدير تقرير المصاريف (miza_expenses_$stamp.csv).'
              : 'Your expense report (miza_expenses_$stamp.csv) was exported.',
      channel: NotificationChannel.alerts,
      kind: 'csv_export',
    );

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/csv')],
      subject: 'Miza AI Expenses ($stamp)',
      text:
          'Exported ${expenses.length} expenses from Miza AI ($activeCurrency).',
    );
  }
}
