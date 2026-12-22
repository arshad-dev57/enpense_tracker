import 'package:expense_tracker/core/money.dart';
import 'package:expense_tracker/models/finance_models.dart';

class OcrReceiptResult {
  final bool success;
  final String? merchant;
  final int? amountMinor;
  final DateTime? date;
  final String? message;

  const OcrReceiptResult({
    required this.success,
    this.merchant,
    this.amountMinor,
    this.date,
    this.message,
  });
}

/// Modular OCR provider interface. Only enabled when a real OCR backend/SDK
/// (e.g., Google ML Kit or Vision API) is configured.
abstract class OcrProvider {
  bool get isConfigured;
  String get providerName;
  Future<OcrReceiptResult> scanReceipt(String filePath);
}

class UnconfiguredOcrProvider implements OcrProvider {
  @override
  bool get isConfigured => false;

  @override
  String get providerName => 'Receipt OCR Provider';

  @override
  Future<OcrReceiptResult> scanReceipt(String filePath) async =>
      const OcrReceiptResult(
        success: false,
        message:
            'Receipt OCR provider is not configured. Attach receipts manually or configure an OCR SDK/API.',
      );
}

/// Modular Bank Sync provider interface (Plaid / Open Banking).
abstract class BankSyncProvider {
  bool get isConfigured;
  String get providerName;
  Future<String> syncAccounts();
}

class UnconfiguredBankSyncProvider implements BankSyncProvider {
  @override
  bool get isConfigured => false;

  @override
  String get providerName => 'Bank Sync Provider';

  @override
  Future<String> syncAccounts() async =>
      'Live bank sync is not configured. Use Statement CSV Import for bank reconciliation.';
}

class AiAnswer {
  final String answer;
  final bool isEstimate;
  final bool usesExternalLlm;

  const AiAnswer({
    required this.answer,
    this.isEstimate = false,
    this.usesExternalLlm = false,
  });
}

/// Modular AI assistant interface.
abstract class AiAssistantProvider {
  bool get isExternalLlmConfigured;
  AiAnswer answerQuestion({
    required String question,
    required List<TxnModel> txns,
    required List<AccountModel> accounts,
    required List<DebtModel> debts,
    required Map<String, int> balances,
  });
}

/// Local deterministic query engine that answers strictly from actual user
/// ledger data without inventing any figures.
class LocalFinanceAiAssistant implements AiAssistantProvider {
  @override
  bool get isExternalLlmConfigured => false;

  @override
  AiAnswer answerQuestion({
    required String question,
    required List<TxnModel> txns,
    required List<AccountModel> accounts,
    required List<DebtModel> debts,
    required Map<String, int> balances,
  }) {
    final q = question.toLowerCase().trim();
    if (q.isEmpty) {
      return const AiAnswer(
          answer: 'Ask a question like "How much did I spend on food last month?"');
    }

    final now = DateTime.now();
    final isLastMonth = q.contains('last month') || q.contains('pichle');
    final targetMonth = isLastMonth
        ? DateTime(now.year, now.month - 1)
        : DateTime(now.year, now.month);
    final periodLabel = isLastMonth ? 'last month' : 'this month';

    // Match category if mentioned
    const knownCats = [
      'food',
      'transport',
      'bills',
      'shopping',
      'health',
      'family',
      'fun',
      'salary',
      'other',
    ];
    String? matchedCat;
    for (final c in knownCats) {
      if (q.contains(c)) {
        matchedCat = c[0].toUpperCase() + c.substring(1);
        break;
      }
    }

    if (q.contains('balance') || q.contains('total')) {
      final totalMinor = balances.values.fold<int>(0, (s, v) => s + v);
      return AiAnswer(
        answer:
            'Your total current balance across ${accounts.length} account(s) is ${Money.format(totalMinor)}.',
      );
    }

    if (q.contains('receive') ||
        q.contains('receivable') ||
        q.contains('owe me') ||
        q.contains('lene')) {
      final rec = debts
          .where((d) => d.kind == DebtKind.receivable)
          .fold<int>(0, (s, d) => s + d.remainingMinor);
      return AiAnswer(
        answer: 'Total outstanding receivables owed to you: ${Money.format(rec)}.',
      );
    }

    if (q.contains('pay') ||
        q.contains('payable') ||
        q.contains('i owe') ||
        q.contains('dene')) {
      final pay = debts
          .where((d) => d.kind == DebtKind.payable)
          .fold<int>(0, (s, d) => s + d.remainingMinor);
      return AiAnswer(
        answer: 'Total outstanding payables you owe: ${Money.format(pay)}.',
      );
    }

    if (q.contains('income') || q.contains('earn')) {
      final inc = txns.where((t) {
        final d = DateTime.tryParse(t.dateIso);
        return t.type == TxnType.income &&
            d != null &&
            d.year == targetMonth.year &&
            d.month == targetMonth.month;
      }).fold<int>(0, (s, t) => s + t.amountMinor);
      return AiAnswer(
        answer: 'Recorded income for $periodLabel: ${Money.format(inc)}.',
      );
    }

    // Default: spending query (optionally filtered by category)
    var spentMinor = 0;
    for (final t in txns) {
      final d = DateTime.tryParse(t.dateIso);
      if (d == null ||
          d.year != targetMonth.year ||
          d.month != targetMonth.month) {
        continue;
      }
      if (t.type == TxnType.expense) {
        if (t.splits.isNotEmpty) {
          for (final sp in t.splits) {
            if (matchedCat == null || sp.category == matchedCat) {
              spentMinor += sp.amountMinor;
            }
          }
        } else if (matchedCat == null || t.category == matchedCat) {
          spentMinor += t.amountMinor;
        }
      } else if (t.type == TxnType.refund) {
        if (matchedCat == null || t.category == matchedCat) {
          spentMinor -= t.amountMinor;
        }
      }
    }
    if (spentMinor < 0) spentMinor = 0;

    final catLabel = matchedCat ?? 'all categories';
    return AiAnswer(
      answer:
          'Actual recorded spending on $catLabel for $periodLabel: ${Money.format(spentMinor)}.',
    );
  }
}
