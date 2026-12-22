import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/models/finance_models.dart';
import 'package:expense_tracker/services/notification_service.dart';
import 'package:expense_tracker/services/subscription_service.dart';
import 'package:expense_tracker/store/store.dart';
import 'package:expense_tracker/widgets/shared_ui.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> addRuleDialog() async {
    if (!store.hasFeature(PremiumFeature.autoCategorizationRules)) {
      showPremiumGateDialog('Auto-Categorization Rules');
      return;
    }
    final kwCtrl = TextEditingController();
    String cat = 'Food';
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('New Categorization Rule'),
        content: StatefulBuilder(
          builder: (ctx, setS) => Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: kwCtrl,
              decoration: const InputDecoration(labelText: 'Keyword (e.g. uber, kfc)'),
            ),
            DropdownButton<String>(
              value: cat,
              isExpanded: true,
              items: cats.keys
                  .map((c) => DropdownMenuItem(value: c, child: Text('${cats[c]} $c')))
                  .toList(),
              onChanged: (v) => setS(() => cat = v ?? 'Food'),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Get.back(result: true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && kwCtrl.text.trim().isNotEmpty) {
      store.addRule(kwCtrl.text.trim(), cat);
    }
  }

  Future<void> addHouseholdMemberDialog() async {
    if (!store.hasFeature(PremiumFeature.householdWorkspace)) {
      showPremiumGateDialog('Family / Household Workspace');
      return;
    }
    final nameCtrl = TextEditingController();
    var role = HouseholdRole.editor;
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Add Household Member'),
        content: StatefulBuilder(
          builder: (ctx, setS) => Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
            DropdownButton<HouseholdRole>(
              value: role,
              isExpanded: true,
              items: HouseholdRole.values
                  .map((r) => DropdownMenuItem(value: r, child: Text(r.name.capitalizeFirst!)))
                  .toList(),
              onChanged: (v) => setS(() => role = v ?? HouseholdRole.editor),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Get.back(result: true), child: const Text('Add')),
        ],
      ),
    );
    if (ok == true && nameCtrl.text.trim().isNotEmpty) {
      store.householdMembers.add(HouseholdMember(
        id: newId(),
        name: nameCtrl.text.trim(),
        role: role,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final notif = store.notifications;
    final sub = store.subscriptions;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Permissions')),
      body: Obx(() {
        final notifOk = notif?.notificationGranted.value ?? false;
        final exactOk = notif?.exactAlarmGranted.value ?? false;
        final mode = notif?.lastDeliveryMode.value ?? NotificationDeliveryMode.disabled;
        final tzName = notif?.currentTimezone.value ?? 'UTC';
        final ent = sub?.state.value ?? const EntitlementState();

        return ListView(padding: EdgeInsets.all(20.w), children: [
          header('Notifications & Delivery'),
          tile(
            notifOk ? '🔔' : '🔕',
            'Notification Permission',
            notifOk ? 'Granted — alerts can be delivered' : 'Denied — enable in OS settings',
            notifOk ? 'Granted' : 'Denied',
            color: notifOk ? green : red,
            onTap: () => notif?.requestPermissions(),
          ),
          tile(
            exactOk ? '⏱️' : '⚠️',
            'Exact Alarm Permission (Android)',
            exactOk
                ? 'Granted — exact timing requested from OS'
                : 'Denied/Unavailable — using inexact fallback (OS battery saver may delay)',
            mode.name,
            color: exactOk ? green : Colors.orange,
            onTap: () => notif?.requestPermissions(requestExactAlarm: true),
          ),
          tile('🌍', 'Local Timezone', 'Used for scheduled reminders', tzName),
          SizedBox(height: 8.h),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => notif?.requestPermissions(),
                child: const Text('Request Permissions'),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  if (notif == null) return;
                  final res = await notif.rescheduleAll(store.reminders.toList());
                  store.reminders.assignAll(res);
                  Get.snackbar('Rescheduled', 'All active reminders rescheduled.');
                },
                child: const Text('Reschedule All'),
              ),
            ),
          ]),
          header('Subscription & Entitlements'),
          tile(
            ent.isPremium ? '⭐' : '🆓',
            'Current Plan',
            'Status: ${ent.status.name} • Source: ${ent.source}',
            ent.isPremium ? 'Premium' : 'Free',
            color: ent.isPremium ? green : ink,
            onTap: () => Get.toNamed('/premium'),
          ),
          header('Modular Providers'),
          tile(
            '📷',
            store.ocrProvider.providerName,
            store.ocrProvider.isConfigured
                ? 'Configured'
                : 'Not configured (attach receipts manually)',
            store.ocrProvider.isConfigured ? 'Ready' : 'Off',
          ),
          tile(
            '🏛️',
            store.bankSyncProvider.providerName,
            store.bankSyncProvider.isConfigured
                ? 'Configured'
                : 'Not configured (use Statement CSV Import)',
            store.bankSyncProvider.isConfigured ? 'Ready' : 'Off',
          ),
          tile(
            '🤖',
            'AI Assistant Engine',
            store.aiProvider.isExternalLlmConfigured
                ? 'External LLM configured'
                : 'Local ledger query engine active (no external LLM)',
            'Local',
          ),
          header('Auto-Categorization Rules', 'Add', addRuleDialog),
          if (store.rules.isEmpty)
            Text('No custom rules yet.', style: ts(13, FontWeight.w400, muted)),
          for (final r in store.rules)
            tile('🏷️', r.keyword, 'Maps to ${r.category}', r.type.name),
          header('Household Workspace', 'Add member', addHouseholdMemberDialog),
          for (final m in store.householdMembers)
            tile('👤', m.name, 'Role: ${m.role.name}',
                store.activeMemberId.value == m.id ? 'Active' : 'Switch',
                onTap: () => store.activeMemberId.value = m.id),
        ]);
      }),
    );
  }
}

