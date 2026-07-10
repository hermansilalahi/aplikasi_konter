import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class AppFormatters {
  /// Mengubah angka integer menjadi format Rp 50.000
  static String formatRupiah(int nominal) {
    return NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    ).format(nominal);
  }

  /// Mengubah angka integer menjadi format singkat (Contoh: 50k, 1 Jt)
  static String formatRupiahSingkat(int nominal) {
    if (nominal >= 1000000) {
      return '${(nominal / 1000000).toStringAsFixed(0)} Jt';
    } else if (nominal >= 1000) {
      return '${(nominal / 1000).toStringAsFixed(0)}k';
    }
    return nominal.toString();
  }
}

/// Formatter khusus untuk form input TextField (Memberikan titik otomatis saat diketik)
class CurrencyInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.isEmpty) {
      return newValue.copyWith(text: '');
    }
    // Bersihkan semua karakter selain angka
    int value = int.parse(newValue.text.replaceAll(RegExp(r'[^0-9]'), ''));
    // Format ulang menjadi ada pemisah ribuan
    String newText = NumberFormat.currency(
      locale: 'id_ID',
      symbol: '',
      decimalDigits: 0,
    ).format(value);

    return newValue.copyWith(
      text: newText,
      selection: TextSelection.collapsed(offset: newText.length),
    );
  }
}
