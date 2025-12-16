import 'package:intl/intl.dart';

/// Format số nguyên với dấu phân tách hàng nghìn
String formatDecimalInt(int value) {
  return NumberFormat.decimalPattern().format(value);
}
