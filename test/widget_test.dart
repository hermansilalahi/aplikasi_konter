import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// Pastikan nama package ini sesuai dengan nama project di pubspec.yaml
import 'package:aplikasi_konter/main.dart';

void main() {
  testWidgets('Memastikan halaman utama Aplikasi Konter berjalan', (
    WidgetTester tester,
  ) async {
    // Membangun aplikasi kita dan memicu frame pertama.
    await tester.pumpWidget(const KasirApp(initialTitle: 'Aplikasi Konter'));

    // Memeriksa apakah judul AppBar muncul
    expect(find.text('Aplikasi Konter'), findsWidgets);

    // Memeriksa apakah teks keterangan awal muncul
    expect(find.text('Belum ada transaksi bulan ini.'), findsOneWidget);

    // Memeriksa apakah tombol Floating Action Button dengan ikon "add" ada di layar
    expect(find.byIcon(Icons.add), findsOneWidget);
  });
}
