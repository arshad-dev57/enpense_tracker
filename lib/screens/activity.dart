import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/screens/add_txn.dart';
import 'package:expense_tracker/services/report_export_service.dart';
import 'package:expense_tracker/services/subscription_service.dart';
import 'package:expense_tracker/store/store.dart';
import 'package:expense_tracker/widgets/shared_ui.dart';

class Activity extends StatefulWidget {
  const Activity({super.key});
  @override
  State<Activity> createState() => _ActivityState();
}

class _ActivityState extends State<Activity> {
  String q = '', type = 'all', accountFilter = 'all';
  bool biggest = false, sharedOnly = false;

  Future<void> exportCsv() async {
    final accNames = {for (final a in store.accounts) a.id: a.name};
    final file = await ReportExportService.exportTransactionsCsv(
      txns: store.txns.toList(),
      accountNames: accNames,
    );
    await ReportExportService.shareFile(file, 'Kharcha Transactions CSV');
  }

  Future<void> importCsv() async {
    if (!store.hasFeature(PremiumFeature.csvImportAndReconciliation)) {
      showPremiumGateDialog('Statement CSV Import & Reconciliation');
      return;
    }
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );
    if (picked.isEmpty) return;
    final path = picked.single.path;
    if (path == null) return;
    final csvText = await File(path).readAsString();
    final res = store.importStatementCsv(
      csvText: csvText,
      accountId: store.accounts.first.id,
    );
    Get.snackbar(
      'CSV Import Complete',
      'Imported ${res.importedCount}, skipped ${res.duplicateCount} duplicates, ${res.skippedInvalidCount} invalid.',
    );
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final list = store.txns.where((t) {
          if (type != 'all' && t.type.name != type) return false;
          if (accountFilter != 'all' &&
              t.accountId != accountFilter &&
              t.toAccountId != accountFilter) {
            return false;
          }
          if (sharedOnly && !t.isShared) return false;
          final hay =
              '${t.title} ${t.category} ${t.notes} ${t.tags.join(' ')} ${t.clientName ?? ''}'
                  .toLowerCase();
          return hay.contains(q.toLowerCase());
        }).toList();

        if (biggest) {
          list.sort((a, b) => b.amountMinor.compareTo(a.amountMinor));
        }

        return ListView(padding: EdgeInsets.all(20.w), children: [
          Row(children: [
            Expanded(
              child: TextFormField(
                initialValue: q,
                onChanged: (v) => setState(() => q = v),
                decoration: const InputDecoration(
                  hintText: 'Search title, category, #tag, notes',
                  prefixIcon: Icon(Icons.search),
                  filled: true,
                  fillColor: soft,
                  border: OutlineInputBorder(
                    borderSide: BorderSide.none,
                    borderRadius: BorderRadius.all(Radius.circular(30)),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Export CSV',
              onPressed: exportCsv,
              icon: const Icon(Icons.download_outlined),
            ),
            IconButton(
              tooltip: 'Import Statement CSV (Premium)',
              onPressed: importCsv,
              icon: const Icon(Icons.upload_file_outlined),
            ),
          ]),
          SizedBox(height: 10.h),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final f in ['all', 'expense', 'income', 'transfer', 'refund'])
                pill(f.capitalizeFirst!, type == f, () => setState(() => type = f)),
              pill('Biggest first', biggest, () => setState(() => biggest = !biggest)),
              if (store.hasFeature(PremiumFeature.householdWorkspace))
                pill('Shared only', sharedOnly,
                    () => setState(() => sharedOnly = !sharedOnly)),
            ]),
          ),
          SizedBox(height: 6.h),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              pill('All accounts', accountFilter == 'all',
                  () => setState(() => accountFilter = 'all')),
              for (final a in store.accounts)
                pill(a.name, accountFilter == a.id,
                    () => setState(() => accountFilter = a.id)),
            ]),
          ),
          header('${list.length} transactions'),
          if (list.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 24.h),
              child: Text('No matching transactions.', style: ts(14, FontWeight.w400, muted)),
            ),
          for (final t in list)
            txnTile(
              t,
              hidden: store.hide.value,
              onTap: () => Get.to(() => AddTxn(existing: t), fullscreenDialog: true),
            ),
        ]);
      });
}
