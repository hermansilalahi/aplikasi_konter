import 'dart:ui' as ui;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

// --- IMPORT TAMBAHAN UNTUK CETAK DI PC (USB) ---
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../core/notification_helper.dart';

final BlueThermalPrinter bluetooth = BlueThermalPrinter.instance;

// --- FUNGSI PENCARI NAMA PEMILIK REKENING & PROFIL TOKO ---
Future<Map<String, dynamic>> _fetchReceiptData(String accountName) async {
  String displayAccount = accountName;

  if (!accountName.toLowerCase().contains('a.n') &&
      accountName.toUpperCase() != 'LACI' &&
      accountName.toUpperCase() != 'CASHIER' &&
      accountName.toUpperCase() != 'CASH') {
    try {
      var snapshot = await FirebaseFirestore.instance
          .collection('rekening')
          .where('nama', isEqualTo: accountName)
          .get();

      if (snapshot.docs.isNotEmpty) {
        var data = snapshot.docs.first.data();
        String an = data['a.n'] ?? '';
        if (an.isNotEmpty) {
          displayAccount = '$accountName (a.n $an)';
        }
      }
    } catch (e) {
      debugPrint('Error fetch a.n: $e');
    }
  }

  Map<String, dynamic> profilToko = {};
  try {
    var snapToko = await FirebaseFirestore.instance
        .collection('profil_toko')
        .limit(1)
        .get();
    if (snapToko.docs.isNotEmpty) {
      profilToko = snapToko.docs.first.data();
    }
  } catch (e) {
    debugPrint('Error fetch profil toko: $e');
  }

  return {'account': displayAccount, 'profil': profilToko};
}

// --- POPUP STRUK DIGITAL ---
void showReceiptPopup(
  BuildContext context,
  int amount,
  String account,
  String detailTransaksi, {
  DateTime? transactionTime,
  String jenisTransaksi = 'Tarik Tunai',
  int? sisaSaldo,
  int? saldoCash,
  String? idTransaksi,
  String? providerName,
}) {
  String dateTime = DateFormat(
    'dd MMM yyyy, HH:mm',
  ).format(transactionTime ?? DateTime.now());
  final GlobalKey receiptKey = GlobalKey();

  bool isKeluarDana =
      jenisTransaksi == 'Setor Tunai' ||
      jenisTransaksi.contains('Pembayaran') ||
      jenisTransaksi.contains('Tarik Saldo');

  String labelRekening = isKeluarDana ? 'Potong Saldo' : 'Masuk ke';
  String labelPelanggan = isKeluarDana ? 'Tujuan' : 'Pengirim';
  String formattedDetail = detailTransaksi;

  if (jenisTransaksi == 'Isi Saldo' || jenisTransaksi == 'Tarik Saldo') {
    labelPelanggan = 'Keterangan';
  }
  if (jenisTransaksi == 'Transfer Saldo') {
    labelRekening = 'Masuk ke';
    labelPelanggan = 'Keluar dari';
  }
  if (jenisTransaksi == 'Penjualan Produk') {
    labelRekening = 'Pembayaran';
    labelPelanggan = 'Barang';
    formattedDetail = detailTransaksi.replaceAll(', ', '\n');
  }

  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext dialogContext) {
      return FutureBuilder<Map<String, dynamic>>(
        future: _fetchReceiptData(account),
        builder: (context, snapshot) {
          String displayAccount = snapshot.data?['account'] ?? account;
          Map<String, dynamic> profilToko = snapshot.data?['profil'] ?? {};
          String namaToko = (profilToko['nama'] ?? 'APLIKASI KONTER')
              .toString()
              .toUpperCase();

          if (jenisTransaksi == 'Penjualan Produk' &&
              account.toUpperCase() == 'LACI') {
            displayAccount = 'CASH';
          }

          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            child: Container(
              width: 400,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_circle,
                      color: AppColors.success,
                      size: 60,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Transaksi Berhasil!',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: AppColors.success,
                      ),
                    ),
                    const SizedBox(height: 24),

                    RepaintBoundary(
                      key: receiptKey,
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.grey.shade300,
                            width: 2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: Text(
                                namaToko,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Divider(color: Colors.grey, thickness: 1),
                            const SizedBox(height: 8),

                            if (idTransaksi != null) ...[
                              _buildReceiptRow('Ref.', idTransaksi),
                              const SizedBox(height: 8),
                            ],
                            _buildReceiptRow('Jenis', jenisTransaksi),
                            const SizedBox(height: 8),

                            if (providerName != null &&
                                providerName.isNotEmpty) ...[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Provider',
                                    style: TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Image.asset(
                                        'assets/logos/${providerName.toLowerCase().replaceAll(" ", "")}.png',
                                        width: 20,
                                        height: 20,
                                        fit: BoxFit.contain,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                const SizedBox(),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        providerName.toUpperCase(),
                                        style: const TextStyle(
                                          color: AppColors.textBlack,
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                            ],

                            _buildReceiptRow('Waktu', dateTime),
                            const SizedBox(height: 8),

                            _buildReceiptRow(labelRekening, displayAccount),
                            const SizedBox(height: 8),

                            _buildReceiptRow(labelPelanggan, formattedDetail),
                            const SizedBox(height: 8),

                            const Divider(color: Colors.grey, thickness: 1),
                            const SizedBox(height: 8),
                            _buildReceiptRow(
                              'Total Nominal',
                              AppFormatters.formatRupiah(amount),
                              isBold: true,
                            ),

                            if (sisaSaldo != null) ...[
                              const SizedBox(height: 4),
                              _buildReceiptRow(
                                'Sisa Saldo',
                                AppFormatters.formatRupiah(sisaSaldo),
                              ),
                            ],
                            if (saldoCash != null) ...[
                              const SizedBox(height: 4),
                              _buildReceiptRow(
                                'Saldo Laci',
                                AppFormatters.formatRupiah(saldoCash),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    Wrap(
                      alignment: WrapAlignment.spaceEvenly,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.share, color: Colors.blue),
                          tooltip: 'Bagikan Struk',
                          onPressed: () => _shareReceipt(
                            receiptKey,
                            dialogContext,
                            namaToko,
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            if (Platform.isWindows ||
                                Platform.isMacOS ||
                                Platform.isLinux) {
                              _printReceiptDesktop(
                                dialogContext,
                                amount,
                                displayAccount,
                                formattedDetail,
                                dateTime,
                                jenisTransaksi,
                                sisaSaldo,
                                saldoCash,
                                idTransaksi,
                                providerName,
                                profilToko,
                              );
                            } else {
                              bool? isConnected = await bluetooth.isConnected;
                              if (!dialogContext.mounted) return;

                              if (isConnected == true) {
                                _printReceipt(
                                  dialogContext,
                                  amount,
                                  displayAccount,
                                  formattedDetail,
                                  dateTime,
                                  jenisTransaksi,
                                  sisaSaldo,
                                  saldoCash,
                                  idTransaksi,
                                  providerName,
                                  profilToko,
                                );
                              } else {
                                _showNotConnectedAlert(dialogContext);
                              }
                            }
                          },
                          icon: const Icon(
                            Icons.print,
                            color: AppColors.button,
                          ),
                          label: const Text(
                            'Cetak',
                            style: TextStyle(color: AppColors.button),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: AppColors.button),
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.button,
                          ),
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text(
                            'Tutup',
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

Future<void> _shareReceipt(
  GlobalKey key,
  BuildContext context,
  String namaToko,
) async {
  try {
    RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    ui.Image image = await boundary.toImage(pixelRatio: 3.0);
    ByteData? byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    Uint8List pngBytes = byteData!.buffer.asUint8List();

    Directory? directory;
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      directory = await getDownloadsDirectory();
    } else {
      directory = await getTemporaryDirectory();
    }

    String safeTokoName = namaToko.replaceAll(' ', '_');
    final imagePath = await File(
      '${directory!.path}/Struk_$safeTokoName.png',
    ).create();
    await imagePath.writeAsBytes(pngBytes);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(imagePath.path)],
        text: 'Bukti Transaksi $namaToko.\nTerima kasih telah bertransaksi!',
      ),
    );
  } catch (e) {
    if (!context.mounted) return;
    NotificationHelper.showToast(context, 'Gagal membagikan struk.', isError: true);
  }
}

void _showNotConnectedAlert(BuildContext context) {
  showDialog(
    context: context,
    builder: (BuildContext alertContext) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.print_disabled, color: AppColors.error),
            SizedBox(width: 8),
            Text(
              'Printer Terputus',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        content: const Text(
          'Printer Bluetooth belum dihubungkan. Silakan kembali ke halaman utama dan hubungkan printer melalui menu PENGATURAN.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(alertContext),
            child: const Text(
              'Tutup',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      );
    },
  );
}

// --- PERINTAH CETAK BLUETOOTH THERMAL (HP) ---
Future<void> _printReceipt(
  BuildContext context,
  int amount,
  String account,
  String detailTransaksi,
  String dateTime,
  String jenisTransaksi,
  int? sisaSaldo,
  int? saldoCash,
  String? idTransaksi,
  String? providerName,
  Map<String, dynamic> profilToko,
) async {
  try {
    bool isKeluarDana =
        jenisTransaksi == 'Setor Tunai' ||
        jenisTransaksi.contains('Pembayaran') ||
        jenisTransaksi.contains('Tarik Saldo');

    String labelRekening = isKeluarDana ? 'Potong Saldo' : 'Masuk ke';
    String labelPelanggan = isKeluarDana ? 'Tujuan' : 'Pengirim';

    if (jenisTransaksi == 'Isi Saldo' || jenisTransaksi == 'Tarik Saldo') {
      labelPelanggan = 'Keterangan';
    }
    if (jenisTransaksi == 'Transfer Saldo') {
      labelRekening = 'Masuk ke';
      labelPelanggan = 'Keluar dari';
    }
    if (jenisTransaksi == 'Penjualan Produk') {
      labelRekening = 'Pembayaran';
      labelPelanggan = 'Barang';
    }

    String namaToko = (profilToko['nama'] ?? 'APLIKASI KONTER')
        .toString()
        .toUpperCase();
    String alamatToko = (profilToko['alamat'] ?? '').toString();
    String pesanStruk = (profilToko['pesan_struk'] ?? 'Terima Kasih!')
        .toString();

    bluetooth.printNewLine();
    bluetooth.printCustom(namaToko, 2, 1);

    if (alamatToko.isNotEmpty) {
      bluetooth.printCustom(alamatToko, 0, 1);
    }
    bluetooth.printNewLine();
    bluetooth.printCustom("--------------------------------", 0, 1);

    if (idTransaksi != null) {
      bluetooth.printCustom("Ref.: $idTransaksi", 0, 0);
    }
    if (providerName != null && providerName.isNotEmpty) {
      bluetooth.printCustom("Provider: ${providerName.toUpperCase()}", 0, 0);
    }

    bluetooth.printCustom("Jenis: $jenisTransaksi", 0, 0);
    bluetooth.printCustom("Waktu: $dateTime", 0, 0);
    bluetooth.printCustom("$labelRekening: $account", 0, 0);

    if (detailTransaksi.contains('\n')) {
      bluetooth.printCustom("$labelPelanggan:", 0, 0);
      List<String> barisBarang = detailTransaksi.split('\n');
      for (String baris in barisBarang) {
        if (baris.trim().isNotEmpty) {
          bluetooth.printCustom(" ${baris.trim()}", 0, 0);
        }
      }
    } else {
      bluetooth.printCustom("$labelPelanggan: $detailTransaksi", 0, 0);
    }

    bluetooth.printCustom("--------------------------------", 0, 1);
    bluetooth.printLeftRight("TOTAL", AppFormatters.formatRupiah(amount), 1);

    if (sisaSaldo != null) {
      bluetooth.printCustom(
        "Sisa Saldo: ${AppFormatters.formatRupiah(sisaSaldo)}",
        0,
        0,
      );
    }
    if (saldoCash != null) {
      bluetooth.printCustom(
        "Saldo Laci: ${AppFormatters.formatRupiah(saldoCash)}",
        0,
        0,
      );
    }

    bluetooth.printCustom("--------------------------------", 0, 1);
    bluetooth.printNewLine();
    bluetooth.printCustom(pesanStruk, 0, 1);
    bluetooth.printNewLine();
    bluetooth.printNewLine();

    if (!context.mounted) return;

    NotificationHelper.showToast(context, 'Struk berhasil dicetak!', isError: false);
  } catch (e) {
    if (!context.mounted) return;
    NotificationHelper.showToast(context, 'Gagal mencetak: $e', isError: true);
  }
}

// --- CETAK VIA PRINTER KABEL USB (PC) ---
Future<void> _printReceiptDesktop(
  BuildContext context,
  int amount,
  String account,
  String detailTransaksi,
  String dateTime,
  String jenisTransaksi,
  int? sisaSaldo,
  int? saldoCash,
  String? idTransaksi,
  String? providerName,
  Map<String, dynamic> profilToko,
) async {
  try {
    final pdf = pw.Document();

    bool isKeluarDana =
        jenisTransaksi == 'Setor Tunai' ||
        jenisTransaksi.contains('Pembayaran') ||
        jenisTransaksi.contains('Tarik Saldo');

    String labelRekening = isKeluarDana ? 'Potong Saldo' : 'Masuk ke';
    String labelPelanggan = isKeluarDana ? 'Tujuan' : 'Pengirim';

    if (jenisTransaksi == 'Isi Saldo' || jenisTransaksi == 'Tarik Saldo') {
      labelPelanggan = 'Keterangan';
    }
    if (jenisTransaksi == 'Transfer Saldo') {
      labelRekening = 'Masuk ke';
      labelPelanggan = 'Keluar dari';
    }
    if (jenisTransaksi == 'Penjualan Produk') {
      labelRekening = 'Pembayaran';
      labelPelanggan = 'Barang';
    }

    String namaToko = (profilToko['nama'] ?? 'APLIKASI KONTER')
        .toString()
        .toUpperCase();
    String alamatToko = (profilToko['alamat'] ?? '').toString();
    String pesanStruk = (profilToko['pesan_struk'] ?? 'Terima Kasih!')
        .toString();

    // Mengunci layout dengan margin tipis khas gulungan kasir agar tulisan tidak menyusut jauh
    final pageFormat = PdfPageFormat.roll57.copyWith(
      marginLeft: 1.5 * PdfPageFormat.mm,
      marginRight: 1.5 * PdfPageFormat.mm,
      marginTop: 2 * PdfPageFormat.mm,
      marginBottom: 4 * PdfPageFormat.mm,
    );

    pdf.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (pw.Context ctx) {
          return pw.Column(
            crossAxisAlignment: pw
                .CrossAxisAlignment
                .start, // <--- ERROR SEBELUMNYA DI SINI (sudah diperbaiki)
            mainAxisSize: pw.MainAxisSize.min,
            children: [
              // Judul Toko Tengah Sempurna
              pw.Container(
                width: double.infinity,
                child: pw.Text(
                  namaToko,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 11.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              if (alamatToko.isNotEmpty) ...[
                pw.SizedBox(height: 1),
                pw.Container(
                  width: double.infinity,
                  child: pw.Text(
                    alamatToko,
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                ),
              ],
              pw.SizedBox(height: 3),
              pw.Text(
                "--------------------------------------------",
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.SizedBox(height: 3),

              if (idTransaksi != null)
                pw.Text(
                  "Ref. : $idTransaksi",
                  style: const pw.TextStyle(fontSize: 8.5),
                ),
              if (providerName != null && providerName.isNotEmpty)
                pw.Text(
                  "Provider : ${providerName.toUpperCase()}",
                  style: const pw.TextStyle(fontSize: 8.5),
                ),
              pw.Text(
                "Jenis : $jenisTransaksi",
                style: const pw.TextStyle(fontSize: 8.5),
              ),
              pw.Text(
                "Waktu : $dateTime",
                style: const pw.TextStyle(fontSize: 8.5),
              ),
              pw.Text(
                "$labelRekening : $account",
                style: const pw.TextStyle(fontSize: 8.5),
              ),

              if (detailTransaksi.contains('\n')) ...[
                pw.Text(
                  "$labelPelanggan :",
                  style: const pw.TextStyle(fontSize: 8.5),
                ),
                ...detailTransaksi
                    .split('\n')
                    .where((b) => b.trim().isNotEmpty)
                    .map(
                      (b) => pw.Text(
                        " ${b.trim()}",
                        style: const pw.TextStyle(fontSize: 8.5),
                      ),
                    ),
              ] else ...[
                pw.Text(
                  "$labelPelanggan : $detailTransaksi",
                  style: const pw.TextStyle(fontSize: 8.5),
                ),
              ],

              pw.SizedBox(height: 3),
              pw.Text(
                "--------------------------------------------",
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.SizedBox(height: 3),

              // TOTAL SEJAJAR INLINE DENGAN JARAK 1X SPASI & TITIK DUA
              pw.Text(
                "TOTAL : ${AppFormatters.formatRupiah(amount)}",
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 3),

              if (sisaSaldo != null)
                pw.Text(
                  "Sisa Saldo : ${AppFormatters.formatRupiah(sisaSaldo)}",
                  style: const pw.TextStyle(fontSize: 8.5),
                ),
              if (saldoCash != null)
                pw.Text(
                  "Saldo Laci : ${AppFormatters.formatRupiah(saldoCash)}",
                  style: const pw.TextStyle(fontSize: 8.5),
                ),

              pw.SizedBox(height: 3),
              pw.Text(
                "--------------------------------------------",
                style: const pw.TextStyle(fontSize: 8),
              ),
              pw.SizedBox(height: 3),

              // Footer Tengah Sempurna
              pw.Container(
                width: double.infinity,
                child: pw.Text(
                  pesanStruk,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8.5),
                ),
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Struk_$idTransaksi',
      format: pageFormat,
    );
  } catch (e) {
    if (!context.mounted) return;
    NotificationHelper.showToast(context, 'Gagal mencetak di PC: $e', isError: true);
  }
}

Widget _buildReceiptRow(String label, String value, {bool isBold = false}) {
  if (value.contains('\n')) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          textAlign: TextAlign.left,
          style: TextStyle(
            color: AppColors.textBlack,
            fontSize: isBold ? 16 : 14,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  return Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(color: AppColors.textMuted, fontSize: 14),
      ),
      const SizedBox(width: 16),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.right,
          style: TextStyle(
            color: AppColors.textBlack,
            fontSize: isBold ? 16 : 14,
            fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    ],
  );
}




