import 'dart:io';
import 'package:csv/csv.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import 'package:expense_tracker/core/money.dart';
import 'package:expense_tracker/models/finance_models.dart';

class ReportExportService {
  static Future<File> exportTransactionsCsv({
    required List<TxnModel> txns,
    required Map<String, String> accountNames,
  }) async {
    final rows = <List<dynamic>>[
      [
        'ID',
        'Date',
        'Type',
        'Title',
        'Category',
        'Account',
        'ToAccount',
        'Amount(PKR)',
        'Tags',
        'Notes',
      ],
      for (final t in txns)
        [
          t.id,
          t.dateIso,
          t.type.name,
          t.title,
          t.category,
          accountNames[t.accountId] ?? t.accountId,
          t.toAccountId == null ? '' : (accountNames[t.toAccountId!] ?? t.toAccountId!),
          Money.toMajor(t.amountMinor).toStringAsFixed(2),
          t.tags.join(';'),
          t.notes,
        ],
    ];
    final csvData = const CsvEncoder().convert(rows);
    final dir = await getTemporaryDirectory();
    final file = File(
        '${dir.path}/kharcha_transactions_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.csv');
    await file.writeAsString(csvData);
    return file;
  }

  static Future<File> exportFinancialReportPdf({
    required int totalAssetsMinor,
    required int totalLiabilitiesMinor,
    required int netWorthMinor,
    required int periodIncomeMinor,
    required int periodExpenseMinor,
    required Map<String, int> categoryBreakdownMinor,
    required List<DebtModel> debts,
    required List<GoalModel> goals,
  }) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Kharcha Financial Report',
              style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Text(
              'Generated: ${DateFormat('d MMM yyyy, HH:mm').format(DateTime.now())}'),
          pw.SizedBox(height: 16),
          pw.Text('Summary',
              style:
                  pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          pw.Bullet(text: 'Total Assets: ${Money.format(totalAssetsMinor)}'),
          pw.Bullet(
              text: 'Total Liabilities: ${Money.format(totalLiabilitiesMinor)}'),
          pw.Bullet(text: 'Net Worth: ${Money.format(netWorthMinor)}'),
          pw.Bullet(text: 'Period Income: ${Money.format(periodIncomeMinor)}'),
          pw.Bullet(
              text: 'Period Expense: ${Money.format(periodExpenseMinor)}'),
          pw.SizedBox(height: 16),
          pw.Text('Spending by Category',
              style:
                  pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          if (categoryBreakdownMinor.isEmpty)
            pw.Text('No expense entries in selected range.')
          else
            pw.TableHelper.fromTextArray(
              headers: ['Category', 'Spent'],
              data: categoryBreakdownMinor.entries
                  .map((e) => [e.key, Money.format(e.value)])
                  .toList(),
            ),
          pw.SizedBox(height: 16),
          pw.Text('Receivables & Payables',
              style:
                  pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          if (debts.isEmpty)
            pw.Text('No receivables or payables recorded.')
          else
            pw.TableHelper.fromTextArray(
              headers: ['Kind', 'Person', 'Remaining', 'Aging'],
              data: debts
                  .map((d) => [
                        d.kind.name,
                        d.person,
                        Money.format(d.remainingMinor),
                        d.agingBucket,
                      ])
                  .toList(),
            ),
          pw.SizedBox(height: 16),
          pw.Text('Savings Goals',
              style:
                  pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 8),
          if (goals.isEmpty)
            pw.Text('No savings goals recorded.')
          else
            pw.TableHelper.fromTextArray(
              headers: ['Goal', 'Saved', 'Target', 'Progress'],
              data: goals
                  .map((g) => [
                        g.name,
                        Money.format(g.savedMinor),
                        Money.format(g.targetMinor),
                        '${(g.progress * 100).round()}%',
                      ])
                  .toList(),
            ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File(
        '${dir.path}/kharcha_report_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf');
    await file.writeAsBytes(await doc.save());
    return file;
  }

  static Future<void> shareFile(File file, String subject) async {
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], subject: subject),
    );
  }
}

