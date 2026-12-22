import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

const ink = Color(0xFF17171A), blue = Color(0xFF2F5BFF), soft = Color(0xFFF2F3F5);
const muted = Color(0xFF74767D), green = Color(0xFF1E7F4F), red = Color(0xFFC93C37);
const cats = {
  'Food': '🍔', 'Transport': '🛵', 'Bills': '💡', 'Shopping': '🛍️',
  'Health': '💊', 'Family': '🏠', 'Fun': '🎮', 'Salary': '💼', 'Other': '📦',
};

String money(num v) => 'Rs ${NumberFormat('#,##0').format(v)}';
TextStyle ts(double s, [FontWeight w = FontWeight.w400, Color c = ink]) =>
    TextStyle(fontSize: s.sp, fontWeight: w, color: c);
String newId() => DateTime.now().microsecondsSinceEpoch.toString();

