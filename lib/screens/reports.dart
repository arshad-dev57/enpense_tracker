import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/core/money.dart';
import 'package:expense_tracker/models/finance_models.dart';
import 'package:expense_tracker/services/report_export_service.dart';
import 'package:expense_tracker/services/subscription_service.dart';
import 'package:expense_tracker/store/store.dart';
import 'package:expense_tracker/widgets/shared_ui.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  int monthsBack = 0; // 0 = this month, -1 = all time
  final aiCtrl = TextEditingController();
  String? aiAnswer;

  Future<void> exportCsv() async {
    final accNames = {for (final a in store.accounts) a.id: a.name};
    final file = await ReportExportService.exportTransactionsCsv(
      txns: store.txns.toList(),
      accountNames: accNames,
    );
    await ReportExportService.shareFile(file, 'Kharcha CSV Export');
  }

  Future<void> exportPdf() async {
    final catMap = _categoryBreakdown();
    final file = await ReportExportService.exportFinancialReportPdf(
      totalAssetsMinor: store.totalAssetsMinor,
      totalLiabilitiesMinor: store.totalLiabilitiesMinor,
      netWorthMinor: store.netWorthMinor,
      periodIncomeMinor: _periodIncome(),
      periodExpenseMinor: _periodExpense(),
      categoryBreakdownMinor: catMap,
      debts: store.debts.toList(),
      goals: store.goals.toList(),
    );
    await ReportExportService.shareFile(file, 'Kharcha Financial Report PDF');
  }

  int _periodIncome() {
    if (monthsBack >= 0) return store.monthIncomeMinor(back: monthsBack);
    return store.txns
        .where((t) => t.type == TxnType.income)
        .fold<int>(0, (s, t) => s + t.amountMinor);
  }

  int _periodExpense() {
    if (monthsBack >= 0) return store.spentMinor(back: monthsBack);
    return store.txns
        .where((t) => t.type == TxnType.expense)
        .fold<int>(0, (s, t) => s + t.amountMinor);
  }

  Map<String, int> _categoryBreakdown() {
    final out = <String, int>{};
    for (final c in cats.keys.where((c) => c != 'Salary')) {
      final v = monthsBack >= 0
          ? store.spentMinor(cat: c, back: monthsBack)
          : store.txns
              .where((t) => t.type == TxnType.expense && t.category == c)
              .fold<int>(0, (s, t) => s + t.amountMinor);
      if (v > 0) out[c] = v;
    }
    return out;
  }

  Widget metricCard(String label, String value, [Color color = ink]) =>
      Expanded(
        child: Container(
          padding: EdgeInsets.all(14.r),
          decoration: BoxDecoration(
            color: soft,
            borderRadius: BorderRadius.circular(18.r),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: ts(12, FontWeight.w500, muted)),
              SizedBox(height: 4.h),
              FittedBox(
                  child: Text(value, style: ts(18, FontWeight.w800, color))),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Obx(() {
        final inc = _periodIncome();
        final exp = _periodExpense();
        final cashFlow = inc - exp;
        final catMap = _categoryBreakdown();
        final forecast = store.cashForecast();
        final recurringCandidates = store.detectRecurringCandidates();

        return ListView(
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 96.h),
          children: [
            Row(children: [
              Expanded(child: Text('Reports', style: ts(22, FontWeight.w800))),
              TextButton.icon(
                onPressed: exportCsv,
                icon: const Icon(Icons.table_chart_outlined, size: 18),
                label: const Text('CSV'),
              ),
              TextButton.icon(
                onPressed: exportPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('PDF'),
              ),
            ]),
            SizedBox(height: 8.h),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                pill('This month', monthsBack == 0,
                    () => setState(() => monthsBack = 0)),
                pill('Last month', monthsBack == 1,
                    () => setState(() => monthsBack = 1)),
                pill('All time', monthsBack == -1, () {
                  if (!store.hasFeature(PremiumFeature.advancedAnalyticsAndExports)) {
                    showPremiumGateDialog('Custom & All-Time Analytics');
                    return;
                  }
                  setState(() => monthsBack = -1);
                }),
              ]),
            ),
            SizedBox(height: 14.h),
            Row(children: [
              metricCard('Income', Money.format(inc), green),
              SizedBox(width: 10.w),
              metricCard('Expense', Money.format(exp), red),
            ]),
            SizedBox(height: 10.h),
            Row(children: [
              metricCard('Cash Flow', Money.format(cashFlow),
                  cashFlow >= 0 ? green : red),
              SizedBox(width: 10.w),
              metricCard('Net Worth', Money.format(store.netWorthMinor),
                  store.netWorthMinor >= 0 ? ink : red),
            ]),
            header('Net Worth Breakdown'),
            tile('💰', 'Total Assets', 'Accounts + Receivables + Lent + Goals',
                Money.format(store.totalAssetsMinor),
                color: green),
            tile('📉', 'Total Liabilities', 'Payables + Borrowed Loans',
                Money.format(store.totalLiabilitiesMinor),
                color: red),
            header('Spending by Category'),
            if (catMap.isEmpty)
              Text('No expense entries in selected period.',
                  style: ts(13, FontWeight.w400, muted)),
            for (final e in catMap.entries)
              tile(cats[e.key] ?? '📦', e.key,
                  '${exp > 0 ? (e.value / exp * 100).round() : 0}% of spending',
                  Money.format(e.value)),
            header('Receivables & Payables Aging'),
            if (store.debts.isEmpty)
              Text('No receivables or payables.',
                  style: ts(13, FontWeight.w400, muted)),
            for (final d in store.debts.where((d) => !d.isSettled))
              tile(
                d.kind == DebtKind.receivable ? '🤝' : '💸',
                d.person,
                '${d.kind.name.capitalizeFirst} • ${d.agingBucket}',
                Money.format(d.remainingMinor),
                color: d.isOverdue ? red : ink,
              ),
            header('7 / 30 / 90-Day Cash Forecast (Premium)'),
            if (!store.hasFeature(PremiumFeature.cashForecast))
              Card(
                color: soft,
                elevation: 0,
                child: ListTile(
                  title: const Text('Unlock 7, 30 & 90-day cash balance forecast'),
                  subtitle: const Text(
                      'Projects balances from recurring income, bills, receivables, and payables.'),
                  trailing: FilledButton(
                    onPressed: () => Get.toNamed('/premium'),
                    child: const Text('Upgrade'),
                  ),
                ),
              )
            else
              for (final f in forecast)
                tile(
                  '📈',
                  'In ${f.daysAhead} days',
                  'Inflow ${Money.format(f.expectedInflowMinor)} • Outflow ${Money.format(f.expectedOutflowMinor)}',
                  Money.format(f.projectedBalanceMinor),
                ),
            header('AI Finance Assistant (Premium)'),
            if (!store.hasFeature(PremiumFeature.aiAssistant))
              Card(
                color: soft,
                elevation: 0,
                child: ListTile(
                  title: const Text('Ask questions about your actual finances'),
                  subtitle: const Text(
                      'Uses your real recorded transactions — never invents figures.'),
                  trailing: FilledButton(
                    onPressed: () => Get.toNamed('/premium'),
                    child: const Text('Upgrade'),
                  ),
                ),
              )
            else ...[
              Row(children: [
                Expanded(
                  child: TextField(
                    controller: aiCtrl,
                    decoration: const InputDecoration(
                      hintText: 'e.g. How much did I spend on food last month?',
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () {
                    final balances = {
                      for (final a in store.accounts)
                        a.id: store.balanceMinor(a.id)
                    };
                    final ans = store.aiProvider.answerQuestion(
                      question: aiCtrl.text,
                      txns: store.txns.toList(),
                      accounts: store.accounts.toList(),
                      debts: store.debts.toList(),
                      balances: balances,
                    );
                    setState(() => aiAnswer = ans.answer);
                  },
                  icon: const Icon(Icons.send, color: blue),
                ),
              ]),
              if (aiAnswer != null)
                Padding(
                  padding: EdgeInsets.only(top: 8.h),
                  child: Container(
                    padding: EdgeInsets.all(12.r),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE9EEFF),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Text(aiAnswer!, style: ts(13, FontWeight.w600)),
                  ),
                ),
            ],
            if (recurringCandidates.isNotEmpty) ...[
              header('Detected Repeating Expenses'),
              for (final title in recurringCandidates)
                tile('🔄', title, 'Appears multiple times — consider adding to Recurring', 'Detected'),
            ],
            header('Upcoming Dues'),
            for (final r in store.recurrings.where((r) => r.active))
              tile(
                '🧾',
                r.title,
                'Due ${DateFormat('d MMM yyyy').format(DateTime.parse(r.nextDueDateIso))}',
                Money.format(r.amountMinor),
              ),
          ],
        );
      });
}

