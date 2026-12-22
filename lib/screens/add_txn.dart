import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/core/money.dart';
import 'package:expense_tracker/models/finance_models.dart';
import 'package:expense_tracker/services/subscription_service.dart';
import 'package:expense_tracker/store/store.dart';
import 'package:expense_tracker/widgets/shared_ui.dart';

class AddTxn extends StatefulWidget {
  final String initialType;
  final TxnModel? existing;

  const AddTxn({super.key, this.initialType = 'expense', this.existing});

  @override
  State<AddTxn> createState() => _AddTxnState();
}

class _AddTxnState extends State<AddTxn> {
  final amountCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  final tagsCtrl = TextEditingController();
  final clientCtrl = TextEditingController();

  late TxnType type;
  String cat = 'Food';
  late String acc;
  String? to;
  DateTime date = DateTime.now();
  List<String> attachments = [];
  List<TxnSplit> splits = [];
  bool isShared = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      type = e.type;
      amountCtrl.text = Money.toMajor(e.amountMinor).toString();
      noteCtrl.text = e.notes.isNotEmpty ? e.notes : e.title;
      tagsCtrl.text = e.tags.join(', ');
      clientCtrl.text = e.clientName ?? '';
      cat = e.category;
      acc = e.accountId;
      to = e.toAccountId;
      date = DateTime.tryParse(e.dateIso) ?? DateTime.now();
      attachments = [...e.attachments];
      splits = [...e.splits];
      isShared = e.isShared;
    } else {
      type = TxnType.values.firstWhere(
        (t) => t.name == widget.initialType,
        orElse: () => TxnType.expense,
      );
      acc = store.accounts.first.id;
      cat = type == TxnType.income ? 'Salary' : 'Food';
    }
  }

  Widget card(String title, Widget child) => Card(
        color: Colors.white,
        elevation: 3,
        shadowColor: Colors.black12,
        margin: EdgeInsets.only(bottom: 12.h),
        child: Padding(
          padding: EdgeInsets.all(16.r),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: ts(18, FontWeight.w800)),
              SizedBox(height: 10.h),
              child,
            ],
          ),
        ),
      );

  Widget accountPills(String? selected, ValueChanged<String> pick) =>
      Wrap(children: [
        for (final a in store.accounts.where((a) => !a.isArchived))
          pill('${a.name} (${a.currency})', selected == a.id,
              () => setState(() => pick(a.id))),
      ]);

  void guess(String v) {
    if (widget.existing != null) return;
    final guessed = store.guessCategory(v, type: type);
    setState(() => cat = guessed);
  }

  Future<void> pickAttachment() async {
    try {
      final res = await FilePicker.pickFiles();
      if (res.isNotEmpty && res.single.path != null) {
        setState(() => attachments.add(res.single.path!));
      }
    } catch (_) {}
  }

  Future<void> scanReceipt() async {
    if (!store.hasFeature(PremiumFeature.receiptOcr)) {
      showPremiumGateDialog('Receipt OCR Scanning');
      return;
    }
    if (!store.ocrProvider.isConfigured) {
      Get.snackbar(
        'OCR Not Configured',
        'No external OCR provider is configured. Attach receipt image manually instead.',
      );
      return;
    }
    final res = await FilePicker.pickFiles(type: FileType.image);
    if (res.isEmpty) return;
    final path = res.single.path;
    if (path == null) return;
    final ocr = await store.ocrProvider.scanReceipt(path);
    if (!ocr.success) {
      Get.snackbar('OCR', ocr.message ?? 'Could not parse receipt');
      return;
    }
    setState(() {
      attachments.add(path);
      if (ocr.amountMinor != null) {
        amountCtrl.text = Money.toMajor(ocr.amountMinor!).toString();
      }
      if (ocr.merchant != null) noteCtrl.text = ocr.merchant!;
    });
  }

  Future<void> addSplit() async {
    final totalMinor = Money.parseInput(amountCtrl.text);
    if (totalMinor <= 0) {
      Get.snackbar('Enter amount first', 'Write the total amount before splitting.');
      return;
    }
    String splitCat = 'Food';
    final splitCtrl = TextEditingController();
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Add category split'),
        content: StatefulBuilder(
          builder: (ctx, setD) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButton<String>(
                value: splitCat,
                isExpanded: true,
                items: cats.keys
                    .where((c) => c != 'Salary')
                    .map((c) => DropdownMenuItem(value: c, child: Text('${cats[c]} $c')))
                    .toList(),
                onChanged: (v) => setD(() => splitCat = v ?? 'Food'),
              ),
              TextField(
                controller: splitCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Split amount'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Get.back(result: true), child: const Text('Add')),
        ],
      ),
    );
    if (ok == true) {
      final m = Money.parseInput(splitCtrl.text);
      if (m > 0) {
        setState(() => splits.add(TxnSplit(category: splitCat, amountMinor: m)));
      }
    }
  }

  void save() {
    final minor = Money.parseInput(amountCtrl.text);
    if (minor <= 0 || (type == TxnType.transfer && (to == null || to == acc))) {
      Get.snackbar('Check karo', 'Valid amount likho; transfer ke liye do alag accounts chuno');
      return;
    }
    if (splits.isNotEmpty) {
      final sumSplits = splits.fold<int>(0, (s, sp) => s + sp.amountMinor);
      if (sumSplits != minor) {
        Get.snackbar(
          'Split mismatch',
          'Split amounts (${Money.format(sumSplits)}) must equal total (${Money.format(minor)}).',
        );
        return;
      }
    }

    final tags = tagsCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final title = noteCtrl.text.trim().isEmpty
        ? (type == TxnType.transfer ? 'Transfer' : cat)
        : noteCtrl.text.trim();

    final txn = TxnModel(
      id: widget.existing?.id ?? newId(),
      title: title,
      amountMinor: minor,
      type: type,
      accountId: acc,
      toAccountId: type == TxnType.transfer ? to : null,
      category: type == TxnType.income ? 'Salary' : cat,
      dateIso: date.toIso8601String(),
      notes: noteCtrl.text.trim(),
      tags: tags,
      attachments: attachments,
      splits: splits,
      clientName: clientCtrl.text.trim().isEmpty ? null : clientCtrl.text.trim(),
      isShared: isShared,
      createdByMemberId: store.activeMemberId.value,
    );

    if (widget.existing != null) {
      store.updateTxn(txn);
    } else {
      store.addTxn(txn);
    }
    Get.back();
  }

  @override
  Widget build(BuildContext context) {
    final selectedAcc = store.accounts.firstWhereOrNull((a) => a.id == acc);
    final symbol = Money.symbols[selectedAcc?.currency ?? 'PKR'] ?? 'Rs';
    return Scaffold(
      backgroundColor: soft,
      appBar: AppBar(
        backgroundColor: soft,
        title: Text(widget.existing == null ? 'New transaction' : 'Edit transaction'),
        actions: [
          if (widget.existing != null && widget.existing!.type == TxnType.expense)
            TextButton(
              onPressed: () {
                store.refundOrReverseTxn(widget.existing!);
                Get.back();
              },
              child: const Text('Refund'),
            ),
        ],
      ),
      body: ListView(padding: EdgeInsets.all(16.w), children: [
        Wrap(alignment: WrapAlignment.center, children: [
          for (final t in [
            TxnType.expense,
            TxnType.income,
            TxnType.transfer,
            TxnType.refund,
          ])
            pill(t.name.capitalizeFirst!, type == t, () => setState(() => type = t)),
        ]),
        SizedBox(height: 12.h),
        card(
          'Kitna?',
          TextField(
            controller: amountCtrl,
            autofocus: widget.existing == null,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: ts(34, FontWeight.w900),
            decoration: InputDecoration(prefixText: '$symbol ', border: InputBorder.none),
          ),
        ),
        card(
          type == TxnType.income || type == TxnType.refund
              ? 'Kis account mein?'
              : 'Kis account se?',
          accountPills(acc, (v) => acc = v),
        ),
        if (type == TxnType.transfer) card('Kahan?', accountPills(to, (v) => to = v)),
        if (type == TxnType.expense || type == TxnType.refund)
          card(
            'Kis cheez par?',
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(children: [
                for (final c in cats.keys.where((c) => c != 'Salary'))
                  pill('${cats[c]} $c', cat == c, () => setState(() => cat = c)),
              ]),
              SizedBox(height: 8.h),
              Row(children: [
                TextButton.icon(
                  onPressed: addSplit,
                  icon: const Icon(Icons.call_split, size: 18),
                  label: const Text('Split category'),
                ),
                if (splits.isNotEmpty)
                  TextButton(
                    onPressed: () => setState(() => splits.clear()),
                    child: const Text('Clear splits'),
                  ),
              ]),
              for (final sp in splits)
                Text('• ${sp.category}: ${Money.format(sp.amountMinor)}',
                    style: ts(13, FontWeight.w600, muted)),
            ]),
          ),
        card(
          'Details',
          Column(children: [
            TextField(
              controller: noteCtrl,
              onChanged: guess,
              decoration: const InputDecoration(hintText: 'Note, jaise chai ya petrol'),
            ),
            TextField(
              controller: tagsCtrl,
              decoration: const InputDecoration(hintText: 'Tags (comma separated, e.g. work, travel)'),
            ),
            if (type == TxnType.income)
              TextField(
                controller: clientCtrl,
                decoration: const InputDecoration(hintText: 'Client name (optional)'),
              ),
            Row(children: [
              TextButton.icon(
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(DateFormat('d MMM yyyy').format(date)),
                onPressed: () async {
                  final d = await showDatePicker(
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (d != null) setState(() => date = d);
                },
              ),
              const Spacer(),
              TextButton.icon(
                icon: const Icon(Icons.attach_file, size: 18),
                label: Text('Attach (${attachments.length})'),
                onPressed: pickAttachment,
              ),
              TextButton.icon(
                icon: const Icon(Icons.document_scanner_outlined, size: 18),
                label: const Text('OCR'),
                onPressed: scanReceipt,
              ),
            ]),
            if (store.hasFeature(PremiumFeature.householdWorkspace))
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Shared household transaction'),
                value: isShared,
                onChanged: (v) => setState(() => isShared = v),
              ),
          ]),
        ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(16.w),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ink,
              minimumSize: Size.fromHeight(52.h),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
            ),
            onPressed: save,
            child: const Text('Save'),
          ),
        ),
      ),
    );
  }
}
