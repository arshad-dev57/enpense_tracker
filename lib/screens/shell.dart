import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:expense_tracker/core/app_constants.dart';
import 'package:expense_tracker/screens/activity.dart';
import 'package:expense_tracker/screens/add_txn.dart';
import 'package:expense_tracker/screens/home.dart';
import 'package:expense_tracker/screens/plan.dart';
import 'package:expense_tracker/screens/reminders.dart';
import 'package:expense_tracker/screens/reports.dart';
import 'package:expense_tracker/store/store.dart';

class Shell extends StatelessWidget {
  const Shell({super.key});
  @override
  Widget build(BuildContext context) {
    const icons = [
      Icons.home_outlined,
      Icons.search,
      Icons.savings_outlined,
      Icons.bar_chart_outlined,
      Icons.notifications_outlined,
    ];
    const names = ['Home', 'Activity', 'Plan', 'Reports', 'Alerts'];
    return Obx(() => Scaffold(
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: const [
                  Home(),
                  Activity(),
                  Plan(),
                  ReportsScreen(),
                  RemindersScreen(),
                ][store.tab.value.clamp(0, 4)],
              ),
            ),
          ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: blue,
            foregroundColor: Colors.white,
            onPressed: () => Get.to(() => const AddTxn(), fullscreenDialog: true),
            icon: const Icon(Icons.add),
            label: const Text('Add'),
          ),
          bottomNavigationBar: SafeArea(
            child: Container(
              margin: EdgeInsets.fromLTRB(14.w, 0, 14.w, 8.h),
              padding: EdgeInsets.symmetric(horizontal: 6.r, vertical: 6.r),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(40),
                boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 20)],
              ),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                for (var i = 0; i < 5; i++)
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () => store.tab.value = i,
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                          decoration: BoxDecoration(
                            color: store.tab.value == i ? soft : null,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icons[i],
                                  size: 20,
                                  color: store.tab.value == i ? blue : ink),
                              Text(names[i],
                                  style: ts(11, FontWeight.w600,
                                      store.tab.value == i ? blue : ink)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ));
  }
}
