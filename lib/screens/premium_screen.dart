import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/services/subscription_service.dart';
import 'package:expense_tracker/store/store.dart';
import 'package:expense_tracker/widgets/shared_ui.dart';

class PremiumScreen extends StatelessWidget {
  const PremiumScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sub = store.subscriptions;
    return Scaffold(
      appBar: AppBar(title: const Text('Kharcha Premium')),
      body: Obx(() {
        final ent = sub?.state.value ?? const EntitlementState();
        final msg = sub?.lastMessage.value ?? '';

        return ListView(padding: EdgeInsets.all(20.w), children: [
          Container(
            padding: EdgeInsets.all(20.r),
            decoration: BoxDecoration(
              color: ink,
              borderRadius: BorderRadius.circular(24.r),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ent.isPremium ? 'Kharcha Premium Active' : 'Kharcha Free Tier',
                  style: ts(22, FontWeight.w900, Colors.white),
                ),
                SizedBox(height: 6.h),
                Text(
                  'Status: ${ent.status.name.capitalizeFirst}'
                  '${ent.expiresAtIso != null ? ' • Expires ${DateFormat('d MMM yyyy').format(DateTime.parse(ent.expiresAtIso!))}' : ''}',
                  style: ts(13, FontWeight.w500, Colors.white70),
                ),
                if (msg.isNotEmpty) ...[
                  SizedBox(height: 8.h),
                  Text(msg, style: ts(12, FontWeight.w400, Colors.amberAccent)),
                ],
              ],
            ),
          ),
          header('Included in Premium'),
          for (final item in const [
            ('♾️', 'Unlimited Accounts, Reminders, Budgets & Goals'),
            ('📈', '7 / 30 / 90-Day Cash Balance Forecast'),
            ('📊', 'Advanced Analytics, All-Time Filters & Detailed Exports'),
            ('👨‍👩‍👧', 'Family / Shared Household Workspace with Roles'),
            ('📥', 'Statement CSV Import & Duplicate Reconciliation'),
            ('🏷️', 'Auto-Categorization Rules & Subscription Detection'),
            ('🤖', 'AI Finance Assistant (grounded in actual data)'),
            ('💱', 'Multi-Currency Accounts & Client Income Tracking'),
          ])
            tile(item.$1, item.$2, 'Included in Premium', '✓', color: green),
          header('Activate Directly (No Payment Required)'),
          Card(
            color: soft,
            elevation: 0,
            child: ListTile(
              title: Text('Monthly Plan', style: ts(15, FontWeight.w700)),
              subtitle: Text('30 days full Premium access',
                  style: ts(12, FontWeight.w400, muted)),
              trailing: FilledButton(
                onPressed: () => sub?.activatePremium(plan: 'monthly'),
                child: const Text('Activate'),
              ),
            ),
          ),
          SizedBox(height: 8.h),
          Card(
            color: soft,
            elevation: 0,
            child: ListTile(
              title: Text('Yearly Plan', style: ts(15, FontWeight.w700)),
              subtitle: Text('365 days full Premium access',
                  style: ts(12, FontWeight.w400, muted)),
              trailing: FilledButton(
                onPressed: () => sub?.activatePremium(plan: 'yearly'),
                child: const Text('Activate'),
              ),
            ),
          ),
          if (ent.isPremium) ...[
            SizedBox(height: 16.h),
            OutlinedButton(
              onPressed: () => sub?.cancelSubscription(),
              child: const Text('Cancel Plan'),
            ),
          ],
        ]);
      }),
    );
  }
}
