import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/models/finance_models.dart';
import 'package:expense_tracker/services/subscription_service.dart';
import 'package:expense_tracker/store/store.dart';
import 'package:expense_tracker/widgets/shared_ui.dart';

class RemindersScreen extends StatelessWidget {
  const RemindersScreen({super.key});

  Future<void> openEditor({ReminderModel? existing}) async {
    if (existing == null && !store.canAddReminder) {
      showPremiumGateDialog('Unlimited Reminders');
      return;
    }
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final bodyCtrl = TextEditingController(text: existing?.body ?? '');
    DateTime when = existing?.effectiveDateTime ??
        DateTime.now().add(const Duration(hours: 1));
    RepeatFrequency repeat = existing?.repeat ?? RepeatFrequency.once;
    ReminderLinkType linkType = existing?.linkedType ?? ReminderLinkType.none;
    final selectedPreAlerts = <int>{...(existing?.preAlertsMinutes ?? [])};

    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: Text(existing == null ? 'New Reminder' : 'Edit Reminder'),
        content: StatefulBuilder(
          builder: (ctx, setS) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: bodyCtrl,
                  decoration: const InputDecoration(labelText: 'Notes (optional)'),
                ),
                SizedBox(height: 8.h),
                TextButton.icon(
                  icon: const Icon(Icons.schedule, size: 18),
                  label: Text(DateFormat('EEE, d MMM • HH:mm').format(when)),
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: when,
                      firstDate: DateTime.now().subtract(const Duration(days: 1)),
                      lastDate: DateTime(2035),
                    );
                    if (d == null || !ctx.mounted) return;
                    final t = await showTimePicker(
                      context: ctx,
                      initialTime: TimeOfDay.fromDateTime(when),
                    );
                    if (t != null) {
                      setS(() => when =
                          DateTime(d.year, d.month, d.day, t.hour, t.minute));
                    }
                  },
                ),
                DropdownButton<RepeatFrequency>(
                  value: repeat,
                  isExpanded: true,
                  items: [
                    RepeatFrequency.once,
                    RepeatFrequency.daily,
                    RepeatFrequency.weekly,
                    RepeatFrequency.monthly,
                  ]
                      .map((f) => DropdownMenuItem(
                          value: f, child: Text('Repeat: ${f.name}')))
                      .toList(),
                  onChanged: (v) =>
                      setS(() => repeat = v ?? RepeatFrequency.once),
                ),
                DropdownButton<ReminderLinkType>(
                  value: linkType,
                  isExpanded: true,
                  items: ReminderLinkType.values
                      .map((l) => DropdownMenuItem(
                          value: l, child: Text('Link: ${l.name}')))
                      .toList(),
                  onChanged: (v) =>
                      setS(() => linkType = v ?? ReminderLinkType.none),
                ),
                SizedBox(height: 6.h),
                Text('Pre-due alerts:', style: ts(12, FontWeight.w700, muted)),
                Wrap(spacing: 6, children: [
                  for (final entry in {
                    15: '15m',
                    60: '1h',
                    1440: '1d',
                  }.entries)
                    FilterChip(
                      label: Text(entry.value),
                      selected: selectedPreAlerts.contains(entry.key),
                      onSelected: (on) {
                        if (on &&
                            selectedPreAlerts.isNotEmpty &&
                            !store.hasFeature(
                                PremiumFeature.advancedRepeatingReminders)) {
                          showPremiumGateDialog('Multiple Pre-Due Alerts');
                          return;
                        }
                        setS(() => on
                            ? selectedPreAlerts.add(entry.key)
                            : selectedPreAlerts.remove(entry.key));
                      },
                    ),
                ]),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Get.back(result: false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Get.back(result: true),
              child: const Text('Save')),
        ],
      ),
    );

    if (ok == true && titleCtrl.text.trim().isNotEmpty) {
      await store.notifications?.requestPermissions();
      final model = ReminderModel(
        id: existing?.id ?? newId(),
        title: titleCtrl.text.trim(),
        body: bodyCtrl.text.trim(),
        scheduledAtIso: when.toIso8601String(),
        repeat: repeat,
        preAlertsMinutes: selectedPreAlerts.toList()..sort(),
        done: existing?.done ?? false,
        linkedType: linkType,
        linkedId: existing?.linkedId,
        notificationIds: existing?.notificationIds ?? const [],
      );
      await store.addOrUpdateReminder(model);
    }
  }

  @override
  Widget build(BuildContext context) {
    final notif = store.notifications;
    return Obx(() {
      final granted = notif?.notificationGranted.value ?? false;
      final exact = notif?.exactAlarmGranted.value ?? false;
      return ListView(
        padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 96.h),
        children: [
          if (!granted)
            Container(
              padding: EdgeInsets.all(14.r),
              margin: EdgeInsets.only(bottom: 12.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFFEFEF),
                borderRadius: BorderRadius.circular(14.r),
              ),
              child: Row(children: [
                const Icon(Icons.notifications_off_outlined, color: red),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    'Notifications are disabled. Enable permission to receive alerts.',
                    style: ts(13, FontWeight.w600, red),
                  ),
                ),
                TextButton(
                  onPressed: () => notif?.requestPermissions(),
                  child: const Text('Enable'),
                ),
              ]),
            )
          else if (!exact)
            Container(
              padding: EdgeInsets.all(14.r),
              margin: EdgeInsets.only(bottom: 12.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7E6),
                borderRadius: BorderRadius.circular(14.r),
              ),
              child: Row(children: [
                const Icon(Icons.schedule, color: Colors.orange),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    'Exact-alarm permission not granted; using OS inexact fallback (delivery timing may vary under battery saver).',
                    style: ts(12, FontWeight.w500),
                  ),
                ),
              ]),
            ),
          header('Reminders & Alerts', 'Add', () => openEditor()),
          if (store.reminders.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 20.h),
              child: Text(
                'No reminders yet. Tap Add to create a custom alert or link one to a bill/debt/goal.',
                style: ts(14, FontWeight.w400, muted),
              ),
            ),
          for (final r in store.reminders)
            Card(
              color: soft,
              elevation: 0,
              margin: EdgeInsets.only(bottom: 10.h),
              child: ListTile(
                leading: Checkbox(
                  value: r.done,
                  onChanged: (_) => store.toggleReminderDone(r.id),
                ),
                title: Text(
                  r.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    decoration: r.done ? TextDecoration.lineThrough : null,
                  ),
                ),
                subtitle: Text(
                  '${DateFormat('EEE, d MMM • HH:mm').format(r.effectiveDateTime)} • ${r.repeat.name}'
                  '${r.linkedType != ReminderLinkType.none ? ' • ${r.linkedType.name}' : ''}'
                  '${r.snoozedUntilIso != null ? ' (Snoozed)' : ''}',
                  style: ts(12, FontWeight.w400, muted),
                ),
                onTap: () => openEditor(existing: r),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == '15m') {
                      await store.snoozeReminder(
                          r.id, const Duration(minutes: 15));
                    } else if (v == '1h') {
                      await store.snoozeReminder(
                          r.id, const Duration(hours: 1));
                    } else if (v == '1d') {
                      await store.snoozeReminder(r.id, const Duration(days: 1));
                    } else if (v == 'del') {
                      await store.deleteReminder(r.id);
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: '15m', child: Text('Snooze 15m')),
                    PopupMenuItem(value: '1h', child: Text('Snooze 1h')),
                    PopupMenuItem(value: '1d', child: Text('Snooze 1d')),
                    PopupMenuItem(value: 'del', child: Text('Delete')),
                  ],
                ),
              ),
            ),
        ],
      );
    });
  }
}
