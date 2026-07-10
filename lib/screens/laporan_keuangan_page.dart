import 'dart:math';
import 'package:flutter/material.dart';
import '../core/notification_helper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../core/responsive_helper.dart'; // Tambahan untuk mengunci lebar layar PC

class LaporanKeuanganPage extends StatefulWidget {
  const LaporanKeuanganPage({super.key});

  @override
  State<LaporanKeuanganPage> createState() => _LaporanKeuanganPageState();
}

class _LaporanKeuanganPageState extends State<LaporanKeuanganPage> {
  int _currentIndex = 0;

  // --- State Filter Waktu Grafik Profit (Tab 0) ---
  int _selectedYear = DateTime.now().year;
  int _selectedMonth = DateTime.now().month;
  int _selectedWeekForDaily = 1;

  // --- State Filter Waktu Rekap Sales (Tab 1) ---
  int _salesSelectedYear = DateTime.now().year;
  int _salesSelectedMonth = 0; // 0 = Sepanjang Tahun

  // --- State Filter Waktu Pengeluaran (Tab 2) ---
  int _expenseSelectedYear = DateTime.now().year;
  int _expenseSelectedMonth = 0; // 0 = Sepanjang Tahun

  // --- State Filter Waktu Ekspor Transaksi (Tab 3) ---
  int _exportSelectedYear = DateTime.now().year;
  int _exportSelectedMonth = 0; // 0 = Sepanjang Tahun

  // Kamus Waktu Manual
  final List<String> _namaBulan = [
    'Sepanjang Tahun',
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  final List<String> _namaHariSingkat = [
    '',
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  final List<String> _namaHariFull = [
    '',
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  @override
  void initState() {
    super.initState();
    int today = DateTime.now().day;
    if (today <= 7) {
      _selectedWeekForDaily = 1;
    } else if (today <= 14) {
      _selectedWeekForDaily = 2;
    } else if (today <= 21) {
      _selectedWeekForDaily = 3;
    } else if (today <= 28) {
      _selectedWeekForDaily = 4;
    } else {
      _selectedWeekForDaily = 5;
    }
  }

  // --- BAGIAN DINAMIS BODY ---
  Widget _buildBody() {
    switch (_currentIndex) {
      case 0:
        return _buildGrafikTab();
      case 1:
        return _buildSalesTab();
      case 2:
        return _buildPengeluaranTab();
      case 3:
        return _buildEksporTab();
      default:
        return const SizedBox();
    }
  }

  // ===========================================================================
  // FUNGSI EKSPOR PDF 1: HALAMAN PENGELUARAN (RINCIAN KEUANGAN)
  // ===========================================================================
  Future<void> _exportPengeluaranPDF({
    required int year,
    required int month,
    required List<int> profitList,
    required List<Map<String, int>> expenseList,
    required Map<String, int> totalExpenseMap,
  }) async {
    final pdf = pw.Document();

    int tProfit = profitList.fold(0, (a, b) => a + b);
    int tModal = totalExpenseMap['Modal Usaha'] ?? 0;
    int tPribadi = totalExpenseMap['Kantong Pribadi'] ?? 0;
    int tGaji = totalExpenseMap['Penggajian'] ?? 0;
    int tLain = totalExpenseMap['Lain-lain'] ?? 0;
    int tKeluar = tModal + tPribadi + tGaji + tLain;
    int tBersih = tProfit - tKeluar;

    String periodeStr = month == 0
        ? "Tahun $year"
        : "${_namaBulan[month]} $year";

    List<pw.TableRow> tableRows = [];

    // Header Row
    tableRows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.blue900),
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              'Periode',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              'Profit',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              'Modal Usaha',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              'Pribadi',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              'Gaji',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              'Lain-lain',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              'Bersih',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              textAlign: pw.TextAlign.right,
            ),
          ),
        ],
      ),
    );

    // Data Rows
    for (int i = 0; i < profitList.length; i++) {
      int pProfit = profitList[i];
      int pModal = expenseList[i]['Modal Usaha'] ?? 0;
      int pPribadi = expenseList[i]['Kantong Pribadi'] ?? 0;
      int pGaji = expenseList[i]['Penggajian'] ?? 0;
      int pLain = expenseList[i]['Lain-lain'] ?? 0;
      int pTotalKeluar = pModal + pPribadi + pGaji + pLain;
      int pBersih = pProfit - pTotalKeluar;

      if (pProfit == 0 && pTotalKeluar == 0) continue;

      String labelPeriod = month == 0 ? _namaBulan[i + 1] : "Minggu ${i + 1}";

      tableRows.add(
        pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                labelPeriod,
                style: const pw.TextStyle(fontSize: 9),
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                AppFormatters.formatRupiahSingkat(
                  pProfit,
                ).replaceAll('Rp ', ''),
                style: const pw.TextStyle(fontSize: 9),
                textAlign: pw.TextAlign.right,
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                AppFormatters.formatRupiahSingkat(pModal).replaceAll('Rp ', ''),
                style: const pw.TextStyle(fontSize: 9),
                textAlign: pw.TextAlign.right,
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                AppFormatters.formatRupiahSingkat(
                  pPribadi,
                ).replaceAll('Rp ', ''),
                style: const pw.TextStyle(fontSize: 9),
                textAlign: pw.TextAlign.right,
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                AppFormatters.formatRupiahSingkat(pGaji).replaceAll('Rp ', ''),
                style: const pw.TextStyle(fontSize: 9),
                textAlign: pw.TextAlign.right,
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                AppFormatters.formatRupiahSingkat(pLain).replaceAll('Rp ', ''),
                style: const pw.TextStyle(fontSize: 9),
                textAlign: pw.TextAlign.right,
              ),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pw.Text(
                AppFormatters.formatRupiahSingkat(
                  pBersih,
                ).replaceAll('Rp ', ''),
                style: const pw.TextStyle(fontSize: 9),
                textAlign: pw.TextAlign.right,
              ),
            ),
          ],
        ),
      );
    }

    // Total Row
    tableRows.add(
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              'TOTAL',
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              AppFormatters.formatRupiahSingkat(tProfit).replaceAll('Rp ', ''),
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              AppFormatters.formatRupiahSingkat(tModal).replaceAll('Rp ', ''),
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              AppFormatters.formatRupiahSingkat(tPribadi).replaceAll('Rp ', ''),
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              AppFormatters.formatRupiahSingkat(tGaji).replaceAll('Rp ', ''),
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              AppFormatters.formatRupiahSingkat(tLain).replaceAll('Rp ', ''),
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              textAlign: pw.TextAlign.right,
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(6),
            child: pw.Text(
              AppFormatters.formatRupiahSingkat(tBersih).replaceAll('Rp ', ''),
              style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
              textAlign: pw.TextAlign.right,
            ),
          ),
        ],
      ),
    );

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Center(
                child: pw.Text(
                  "LAPORAN RINGKASAN KEUANGAN & PENGELUARAN",
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Center(
                child: pw.Text(
                  "Periode: $periodeStr",
                  style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                ),
              ),
              pw.SizedBox(height: 20),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                children: tableRows,
              ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  // ===========================================================================
  // FUNGSI EKSPOR PDF 2: HALAMAN EKSPOR (SEMUA RIWAYAT TRANSAKSI)
  // ===========================================================================
  Future<void> _exportTransaksiPDF({
    required int year,
    required int month,
  }) async {
    DateTime startFilter = month == 0
        ? DateTime(year, 1, 1)
        : DateTime(year, month, 1);
    DateTime endFilter = month == 0
        ? DateTime(year + 1, 1, 1)
        : DateTime(year, month + 1, 1);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          const Center(child: CircularProgressIndicator(color: Colors.white)),
    );

    try {
      var snapshot = await FirebaseFirestore.instance
          .collection('transaksi')
          .where('waktu', isGreaterThanOrEqualTo: startFilter)
          .where('waktu', isLessThan: endFilter)
          .orderBy('waktu', descending: true)
          .get();

      if (!mounted) return;
      Navigator.pop(context); // Tutup loading

      if (snapshot.docs.isEmpty) {
        NotificationHelper.showToast(context, 'Tidak ada data transaksi untuk diekspor.', isError: true);
        return;
      }

      final pdf = pw.Document();
      String periodeStr = month == 0
          ? "Tahun $year"
          : "${_namaBulan[month]} $year";

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(24),
          build: (pw.Context context) {
            return [
              pw.Center(
                child: pw.Text(
                  "LAPORAN RIWAYAT TRANSAKSI TOKO",
                  style: pw.TextStyle(
                    fontSize: 14,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.Center(
                child: pw.Text(
                  "Periode: $periodeStr",
                  style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
                ),
              ),
              pw.SizedBox(height: 15),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey300),
                children: [
                  // Header
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.blue900,
                    ),
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(
                          'Waktu',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 9,
                          ),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(
                          'Jenis Transaksi',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 9,
                          ),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(
                          'Keterangan',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 9,
                          ),
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(
                          'Nominal',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 9,
                          ),
                          textAlign: pw.TextAlign.right,
                        ),
                      ),
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(5),
                        child: pw.Text(
                          'Profit',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 9,
                          ),
                          textAlign: pw.TextAlign.right,
                        ),
                      ),
                    ],
                  ),
                  // Rows
                  ...snapshot.docs.map((doc) {
                    var data = doc.data();
                    Timestamp? wkt = data['waktu'];
                    String dateStr = "-";
                    if (wkt != null) {
                      DateTime dt = wkt.toDate();
                      dateStr =
                          "${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}\n${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}";
                    }

                    String jenis = (data['jenis'] ?? '').toString();
                    int nominal = data['nominal'] ?? 0;
                    int profit = data['biaya_admin'] ?? 0;

                    String detTujuan = (data['detail_tujuan'] ?? '').toString();
                    String detPengirim = (data['detail_pengirim'] ?? '')
                        .toString();
                    String ket = detTujuan != '-'
                        ? detTujuan
                        : (detPengirim != '-' ? detPengirim : '-');

                    return pw.TableRow(
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            dateStr,
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            jenis,
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            ket,
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            AppFormatters.formatRupiahSingkat(
                              nominal,
                            ).replaceAll('Rp ', ''),
                            style: const pw.TextStyle(fontSize: 8),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                        pw.Padding(
                          padding: const pw.EdgeInsets.all(5),
                          child: pw.Text(
                            AppFormatters.formatRupiahSingkat(
                              profit,
                            ).replaceAll('Rp ', ''),
                            style: const pw.TextStyle(fontSize: 8),
                            textAlign: pw.TextAlign.right,
                          ),
                        ),
                      ],
                    );
                  }),
                ],
              ),
            ];
          },
        ),
      );

      await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdf.save(),
      );
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        NotificationHelper.showToast(context, 'Gagal mengeksport PDF: $e', isError: true);
      }
    }
  }

  // ===========================================================================
  // WIDGET KHUSUS: RINGKASAN PROFIT REAL-TIME (HARI, MINGGU, BULAN, TAHUN)
  // ===========================================================================
  Widget _buildTopSummary() {
    DateTime now = DateTime.now();
    DateTime startOfYear = DateTime(now.year, 1, 1);
    DateTime startOfMonth = DateTime(now.year, now.month, 1);

    DateTime startOfWeek = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));
    DateTime startOfDay = DateTime(now.year, now.month, now.day);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('transaksi')
          .where('waktu', isGreaterThanOrEqualTo: startOfYear)
          .snapshots(),
      builder: (context, snapshot) {
        int profitTahun = 0;
        int profitBulan = 0;
        int profitMinggu = 0;
        int profitHari = 0;

        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          for (var doc in snapshot.data!.docs) {
            var data = doc.data() as Map<String, dynamic>;
            String jenis = (data['jenis'] ?? '').toString();

            if (jenis.contains('Isi Saldo') || jenis.contains('Tarik Saldo')) {
              continue;
            }

            int profit = data['biaya_admin'] ?? 0;
            Timestamp? wkt = data['waktu'];

            if (wkt != null && profit > 0) {
              DateTime date = wkt.toDate();

              profitTahun += profit;

              if (date.isAfter(startOfMonth) ||
                  date.isAtSameMomentAs(startOfMonth)) {
                profitBulan += profit;
              }

              if (date.isAfter(startOfWeek) ||
                  date.isAtSameMomentAs(startOfWeek)) {
                profitMinggu += profit;
              }

              if (date.isAfter(startOfDay) ||
                  date.isAtSameMomentAs(startOfDay)) {
                profitHari += profit;
              }
            }
          }
        }

        return Container(
          margin: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.insights, color: AppColors.success, size: 20),
                  SizedBox(width: 8),
                  Text(
                    'RINGKASAN PROFIT REAL-TIME',
                    style: TextStyle(
                      color: Colors.black54,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1, color: Colors.black12),
              const SizedBox(height: 12),

              _buildSummaryRow('Hari Ini', profitHari, isHighlight: true),
              const SizedBox(height: 10),
              _buildSummaryRow('Minggu Ini', profitMinggu),
              const SizedBox(height: 10),
              _buildSummaryRow('Bulan Ini', profitBulan),
              const SizedBox(height: 10),
              _buildSummaryRow('Tahun Ini', profitTahun),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSummaryRow(String label, int value, {bool isHighlight = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: isHighlight ? AppColors.textBlack : Colors.black87,
            fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal,
            fontSize: isHighlight ? 15 : 14,
          ),
        ),
        Text(
          AppFormatters.formatRupiah(value),
          style: TextStyle(
            color: isHighlight ? AppColors.success : AppColors.primary,
            fontWeight: FontWeight.w900,
            fontSize: isHighlight ? 18 : 15,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 1. HALAMAN TAB GRAFIK PROFIT
  // ===========================================================================
  Widget _buildGrafikTab() {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopSummary(),

                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16.0,
                    vertical: 8,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Grafik Bulanan',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            dropdownColor: AppColors.primary,
                            icon: const Icon(
                              Icons.arrow_drop_down,
                              color: Colors.white,
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                            value: _selectedYear,
                            items: List.generate(5, (index) {
                              int year = DateTime.now().year - index + 1;
                              return DropdownMenuItem(
                                value: year,
                                child: Text(year.toString()),
                              );
                            }),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedYear = val);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('transaksi')
                      .where(
                        'waktu',
                        isGreaterThanOrEqualTo: DateTime(_selectedYear, 1, 1),
                      )
                      .where(
                        'waktu',
                        isLessThan: DateTime(_selectedYear + 1, 1, 1),
                      )
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox(
                        height: 120,
                        child: Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      );
                    }

                    List<int> monthlyProfits = List.filled(12, 0);

                    if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                      for (var doc in snapshot.data!.docs) {
                        var data = doc.data() as Map<String, dynamic>;
                        String jenis = (data['jenis'] ?? '').toString();

                        if (jenis.contains('Isi Saldo') ||
                            jenis.contains('Tarik Saldo')) {
                          continue;
                        }

                        int biayaAdmin = data['biaya_admin'] ?? 0;
                        Timestamp? waktu = data['waktu'];

                        if (waktu != null && biayaAdmin > 0) {
                          DateTime date = waktu.toDate();
                          monthlyProfits[date.month - 1] += biayaAdmin;
                        }
                      }
                    }

                    int maxProfit = monthlyProfits.reduce(max);
                    if (maxProfit == 0) maxProfit = 1;

                    List<String> monthLabels = [
                      'Jan',
                      'Feb',
                      'Mar',
                      'Apr',
                      'Mei',
                      'Jun',
                      'Jul',
                      'Agu',
                      'Sep',
                      'Okt',
                      'Nov',
                      'Des',
                    ];

                    return Container(
                      height: 140,
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      padding: const EdgeInsets.only(
                        top: 20,
                        left: 8,
                        right: 8,
                        bottom: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          // PERBAIKAN: Mengurangi chartHeight untuk memberi "ruang napas" font di Windows
                          double chartHeight = constraints.maxHeight - 50;

                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: List.generate(12, (index) {
                              int profit = monthlyProfits[index];
                              double barHeight =
                                  (profit / maxProfit) * chartHeight;
                              if (profit > 0 && barHeight < 4) barHeight = 4;

                              return Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    profit > 0
                                        ? AppFormatters.formatRupiahSingkat(
                                            profit,
                                          ).replaceAll('Rp ', '')
                                        : '0',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 8,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Tooltip(
                                    message:
                                        '${monthLabels[index]}: ${AppFormatters.formatRupiah(profit)}',
                                    triggerMode: TooltipTriggerMode.tap,
                                    child: AnimatedContainer(
                                      duration: const Duration(
                                        milliseconds: 400,
                                      ),
                                      curve: Curves.easeOut,
                                      height: barHeight,
                                      width: 14,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: profit > 0
                                              ? [
                                                  Colors.greenAccent,
                                                  AppColors.success,
                                                ]
                                              : [
                                                  Colors.white24,
                                                  Colors.white10,
                                                ],
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                        ),
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(4),
                                            ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    monthLabels[index],
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              );
                            }),
                          );
                        },
                      ),
                    );
                  },
                ),

                const SizedBox(height: 25),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Grafik Mingguan',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        height: 28,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            dropdownColor: AppColors.primary,
                            icon: const Icon(
                              Icons.arrow_drop_down,
                              color: Colors.white,
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                            value: _selectedMonth,
                            items: List.generate(12, (index) {
                              return DropdownMenuItem(
                                value: index + 1,
                                child: Text(_namaBulan[index + 1]),
                              );
                            }),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedMonth = val);
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('transaksi')
                      .where(
                        'waktu',
                        isGreaterThanOrEqualTo: DateTime(
                          _selectedYear,
                          _selectedMonth,
                          1,
                        ),
                      )
                      .where(
                        'waktu',
                        isLessThan: DateTime(
                          _selectedYear,
                          _selectedMonth + 1,
                          1,
                        ),
                      )
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox(
                        height: 250,
                        child: Center(
                          child: CircularProgressIndicator(color: Colors.white),
                        ),
                      );
                    }

                    List<int> weeklyProfits = List.filled(5, 0);
                    int daysInMonth = DateTime(
                      _selectedYear,
                      _selectedMonth + 1,
                      0,
                    ).day;
                    List<int> dailyProfits = List.filled(daysInMonth, 0);

                    if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
                      for (var doc in snapshot.data!.docs) {
                        var data = doc.data() as Map<String, dynamic>;
                        String jenis = (data['jenis'] ?? '').toString();

                        if (jenis.contains('Isi Saldo') ||
                            jenis.contains('Tarik Saldo')) {
                          continue;
                        }

                        int biayaAdmin = data['biaya_admin'] ?? 0;
                        Timestamp? waktu = data['waktu'];

                        if (waktu != null && biayaAdmin > 0) {
                          DateTime date = waktu.toDate();
                          int day = date.day;

                          int weekIndex = 0;
                          if (day <= 7) {
                            weekIndex = 0;
                          } else if (day <= 14) {
                            weekIndex = 1;
                          } else if (day <= 21) {
                            weekIndex = 2;
                          } else if (day <= 28) {
                            weekIndex = 3;
                          } else {
                            weekIndex = 4;
                          }

                          weeklyProfits[weekIndex] += biayaAdmin;
                          dailyProfits[day - 1] += biayaAdmin;
                        }
                      }
                    }

                    int maxProfitWeekly = weeklyProfits.reduce(max);
                    if (maxProfitWeekly == 0) maxProfitWeekly = 1;

                    List<String> weekLabels = [
                      'Mg 1',
                      'Mg 2',
                      'Mg 3',
                      'Mg 4',
                      'Mg 5',
                    ];

                    int startDayDaily = (_selectedWeekForDaily - 1) * 7 + 1;
                    int endDayDaily = _selectedWeekForDaily * 7;
                    if (endDayDaily > daysInMonth) endDayDaily = daysInMonth;
                    int numDaysInWeek = endDayDaily - startDayDaily + 1;

                    int maxProfitDailyFiltered = 1;
                    for (int i = startDayDaily; i <= endDayDaily; i++) {
                      if (dailyProfits[i - 1] > maxProfitDailyFiltered) {
                        maxProfitDailyFiltered = dailyProfits[i - 1];
                      }
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 120,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          padding: const EdgeInsets.only(
                            top: 15,
                            left: 12,
                            right: 12,
                            bottom: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              // PERBAIKAN: Mengurangi chartHeight untuk memberi "ruang napas" font di Windows
                              double chartHeight = constraints.maxHeight - 50;

                              return Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: List.generate(5, (index) {
                                  int profit = weeklyProfits[index];
                                  double barHeight =
                                      (profit / maxProfitWeekly) * chartHeight;
                                  if (profit > 0 && barHeight < 4) {
                                    barHeight = 4;
                                  }

                                  return Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        profit > 0
                                            ? AppFormatters.formatRupiahSingkat(
                                                profit,
                                              ).replaceAll('Rp ', '')
                                            : '0',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 8,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Tooltip(
                                        message:
                                            '${weekLabels[index]}: ${AppFormatters.formatRupiah(profit)}',
                                        triggerMode: TooltipTriggerMode.tap,
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 400,
                                          ),
                                          curve: Curves.easeOut,
                                          height: barHeight,
                                          width: 28,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: profit > 0
                                                  ? [
                                                      Colors.amber,
                                                      Colors.orangeAccent,
                                                    ]
                                                  : [
                                                      Colors.white24,
                                                      Colors.white10,
                                                    ],
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                            ),
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                  top: Radius.circular(4),
                                                ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        weekLabels[index],
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              );
                            },
                          ),
                        ),

                        const SizedBox(height: 25),

                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16.0),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Grafik Harian',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                ),
                                height: 28,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<int>(
                                    dropdownColor: AppColors.primary,
                                    icon: const Icon(
                                      Icons.arrow_drop_down,
                                      color: Colors.white,
                                    ),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                    value: _selectedWeekForDaily,
                                    items: List.generate(5, (index) {
                                      return DropdownMenuItem(
                                        value: index + 1,
                                        child: Text('Minggu ${index + 1}'),
                                      );
                                    }),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(
                                          () => _selectedWeekForDaily = val,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),

                        Container(
                          height: 120,
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          padding: const EdgeInsets.only(
                            top: 15,
                            left: 12,
                            right: 12,
                            bottom: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              // PERBAIKAN: Mengurangi chartHeight untuk memberi "ruang napas" font di Windows
                              double chartHeight = constraints.maxHeight - 50;

                              return Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: List.generate(numDaysInWeek, (index) {
                                  int currentDay = startDayDaily + index;
                                  int profit = dailyProfits[currentDay - 1];

                                  double barHeight =
                                      (profit / maxProfitDailyFiltered) *
                                      chartHeight;
                                  if (profit > 0 && barHeight < 4) {
                                    barHeight = 4;
                                  }

                                  DateTime iterDate = DateTime(
                                    _selectedYear,
                                    _selectedMonth,
                                    currentDay,
                                  );
                                  String hariSingkat =
                                      _namaHariSingkat[iterDate.weekday];
                                  String hariLengkap =
                                      _namaHariFull[iterDate.weekday];

                                  return Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(
                                        profit > 0
                                            ? AppFormatters.formatRupiahSingkat(
                                                profit,
                                              ).replaceAll('Rp ', '')
                                            : '0',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 8,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Tooltip(
                                        message:
                                            '$hariLengkap, $currentDay ${_namaBulan[_selectedMonth]} $_selectedYear\nProfit: ${AppFormatters.formatRupiah(profit)}',
                                        triggerMode: TooltipTriggerMode.tap,
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 400,
                                          ),
                                          curve: Curves.easeOut,
                                          height: barHeight,
                                          width: 22,
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: profit > 0
                                                  ? [
                                                      Colors.lightBlueAccent,
                                                      Colors.blue,
                                                    ]
                                                  : [
                                                      Colors.white24,
                                                      Colors.white10,
                                                    ],
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                            ),
                                            borderRadius:
                                                const BorderRadius.vertical(
                                                  top: Radius.circular(4),
                                                ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        '$hariSingkat, $currentDay',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 8.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 2. HALAMAN TAB REKAP SALES (DASHBOARD ANALYTICS)
  // ===========================================================================
  Widget _buildSalesTab() {
    return Column(
      children: [
        // --- FILTER TAHUN & BULAN ---
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  height: 35,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      style: const TextStyle(
                        color: AppColors.textBlack,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      value: _salesSelectedMonth,
                      items: List.generate(13, (index) {
                        return DropdownMenuItem(
                          value: index,
                          child: Text(_namaBulan[index]),
                        );
                      }),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _salesSelectedMonth = val);
                        }
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                height: 35,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    style: const TextStyle(
                      color: AppColors.textBlack,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    value: _salesSelectedYear,
                    items: List.generate(5, (index) {
                      int year = DateTime.now().year - index + 1;
                      return DropdownMenuItem(
                        value: year,
                        child: Text(year.toString()),
                      );
                    }),
                    onChanged: (val) {
                      if (val != null) setState(() => _salesSelectedYear = val);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),

        // --- BODY DASHBOARD ---
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            // Kita tarik semua transaksi untuk menghitung "Sepanjang Masa" juga
            stream: FirebaseFirestore.instance
                .collection('transaksi')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(
                  child: Text(
                    'Belum ada data transaksi.',
                    style: TextStyle(color: Colors.white70),
                  ),
                );
              }

              // Variabel Pie 1: Semua Jenis Penjualan
              int cTarikTunai = 0,
                  cSetorTunai = 0,
                  cPembayaran = 0,
                  cPulsaPaket = 0,
                  cProduk = 0;

              // Variabel Pie 2: Voucher vs Barang
              int cVoucher = 0, cBarang = 0;

              // Variabel Pie 3: Cash vs Transfer (Sepanjang Masa)
              int cCashAllTime = 0, cTransferAllTime = 0;

              // Variabel Top 10 Transaksi
              Map<String, int> topTransactionsMap = {};

              // --- MULAI PERHITUNGAN DATA ---
              for (var doc in snapshot.data!.docs) {
                var data = doc.data() as Map<String, dynamic>;
                String jenis = (data['jenis'] ?? '').toString();

                // Abaikan Isi/Tarik Saldo manual (bukan penjualan)
                if (jenis == 'Isi Saldo' || jenis == 'Tarik Saldo') continue;

                Timestamp? waktu = data['waktu'];
                DateTime? date = waktu?.toDate();

                // Cek apakah masuk filter waktu
                bool inTimeRange = false;
                if (date != null && date.year == _salesSelectedYear) {
                  if (_salesSelectedMonth == 0 ||
                      date.month == _salesSelectedMonth) {
                    inTimeRange = true;
                  }
                }

                // 1 & 2. FILTER WAKTU (PIE 1 & PIE 2)
                if (inTimeRange) {
                  if (jenis == 'Tarik Tunai') {
                    cTarikTunai++;
                  } else if (jenis == 'Setor Tunai') {
                    cSetorTunai++;
                  } else if (jenis.startsWith('Pembayaran Pulsa') ||
                      jenis.startsWith('Pembayaran Paket Data')) {
                    cPulsaPaket++;
                  } else if (jenis.startsWith('Pembayaran')) {
                    cPembayaran++;
                  } else if (jenis == 'Penjualan Produk') {
                    cProduk++;

                    // Parsing Detail Barang & Voucher
                    String detail = (data['detail_tujuan'] ?? '').toString();
                    var items = detail.split(',');
                    for (var item in items) {
                      if (item.contains('(Tunai:') ||
                          item.contains('Kembali:')) {
                        continue;
                      }
                      int qty = 1;
                      var match = RegExp(r'(\d+)x').firstMatch(item);
                      if (match != null) {
                        qty = int.tryParse(match.group(1) ?? '1') ?? 1;
                      }

                      if (item.toUpperCase().contains('VOUCHER') ||
                          item.toUpperCase().contains('KARTU') ||
                          item.toUpperCase().contains('GB')) {
                        cVoucher += qty;
                      } else {
                        cBarang += qty;
                      }
                    }
                  }
                }

                // 3. CASH VS TRANSFER SEPANJANG MASA (PIE 3)
                String rekSumber = (data['rekening_sumber'] ?? '')
                    .toString()
                    .toUpperCase();
                String rekTujuan = (data['rekening_tujuan'] ?? '')
                    .toString()
                    .toUpperCase();
                String metodeAdmin = (data['metode_admin'] ?? '')
                    .toString()
                    .toUpperCase();

                bool isCash = false;
                if (jenis == 'Setor Tunai') {
                  isCash = true;
                } else if (jenis == 'Tarik Tunai' && metodeAdmin == 'CASH') {
                  isCash = true;
                } else if (rekSumber == 'LACI' || rekTujuan == 'LACI') {
                  isCash = true;
                }

                if (isCash) {
                  cCashAllTime++;
                } else {
                  cTransferAllTime++;
                }

                // 4. TOP 10 TRANSAKSI SEPANJANG MASA
                if (jenis == 'Penjualan Produk') {
                  String detailTujuan = (data['detail_tujuan'] ?? '')
                      .toString();
                  var items = detailTujuan.split(',');
                  for (var item in items) {
                    if (item.contains('(Tunai:') || item.contains('Kembali:')) {
                      continue;
                    }
                    item = item.trim();
                    int qty = 1;
                    String itemName = item;
                    var match = RegExp(r'^(\d+)x\s+(.*)').firstMatch(item);
                    if (match != null) {
                      qty = int.tryParse(match.group(1) ?? '1') ?? 1;
                      itemName = match.group(2) ?? item;
                    }
                    topTransactionsMap[itemName] =
                        (topTransactionsMap[itemName] ?? 0) + qty;
                  }
                } else {
                  String serviceName = jenis;
                  if (jenis.startsWith('Pembayaran') &&
                      !jenis.contains('Pulsa') &&
                      !jenis.contains('Paket Data')) {
                    String kat = (data['kategori_tujuan'] ?? '').toString();
                    if (kat.isNotEmpty) serviceName = 'Tagihan $kat';
                  } else if (jenis.contains('Pulsa') ||
                      jenis.contains('Paket Data')) {
                    String prov = (data['provider'] ?? '').toString();
                    serviceName = '$jenis $prov'.trim();
                  }
                  topTransactionsMap[serviceName] =
                      (topTransactionsMap[serviceName] ?? 0) + 1;
                }
              }

              // --- SORTING TOP 10 ---
              var topEntries = topTransactionsMap.entries.toList();
              topEntries.sort((a, b) => b.value.compareTo(a.value));
              var top10 = topEntries.take(10).toList();
              int maxTopQty = top10.isNotEmpty ? top10.first.value : 1;

              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    // PIE CHART 1: JENIS PENJUALAN
                    _buildPieChartCard(
                      title: 'Distribusi Jenis Penjualan',
                      subtitle: _salesSelectedMonth == 0
                          ? 'Tahun $_salesSelectedYear'
                          : '${_namaBulan[_salesSelectedMonth]} $_salesSelectedYear',
                      dataMap: {
                        'Tarik Tunai': cTarikTunai,
                        'Setor Tunai': cSetorTunai,
                        'Pembayaran': cPembayaran,
                        'Pulsa/Paket': cPulsaPaket,
                        'Produk': cProduk,
                      },
                      colors: [
                        Colors.blue,
                        Colors.green,
                        Colors.orange,
                        Colors.purple,
                        Colors.redAccent,
                      ],
                    ),
                    const SizedBox(height: 16),

                    // PIE CHART 2: VOUCHER VS BARANG
                    _buildPieChartCard(
                      title: 'Kategori Penjualan Produk',
                      subtitle: _salesSelectedMonth == 0
                          ? 'Tahun $_salesSelectedYear'
                          : '${_namaBulan[_salesSelectedMonth]} $_salesSelectedYear',
                      dataMap: {
                        'Voucher/Kartu': cVoucher,
                        'Barang Fisik': cBarang,
                      },
                      colors: [Colors.deepPurpleAccent, Colors.amber],
                    ),
                    const SizedBox(height: 16),

                    // PIE CHART 3: CASH VS TRANSFER (ALL TIME)
                    _buildPieChartCard(
                      title: 'Metode Pembayaran',
                      subtitle: 'Sepanjang Masa',
                      dataMap: {
                        'Uang Tunai (Cash)': cCashAllTime,
                        'Transfer / Saldo': cTransferAllTime,
                      },
                      colors: [
                        const Color(0xFF1ABC9C),
                        const Color(0xFFE74C3C),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // TOP 10 TRANSAKSI (ALL TIME)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(
                                Icons.emoji_events,
                                color: Colors.amber,
                                size: 24,
                              ),
                              SizedBox(width: 8),
                              Text(
                                '10 TRANSAKSI TERLARIS',
                                style: TextStyle(
                                  color: AppColors.textBlack,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                          const Text(
                            'Sepanjang Masa',
                            style: TextStyle(
                              color: Colors.grey,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),

                          if (top10.isEmpty)
                            const Center(
                              child: Text(
                                'Belum ada data transaksi.',
                                style: TextStyle(color: Colors.grey),
                              ),
                            )
                          else
                            Column(
                              children: List.generate(top10.length, (index) {
                                var item = top10[index];
                                double percentage = item.value / maxTopQty;

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12.0),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 20,
                                        child: Text(
                                          '${index + 1}.',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.grey,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    item.key,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 12,
                                                    ),
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                                Text(
                                                  '${item.value}x',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w900,
                                                    color: AppColors.primary,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Stack(
                                              children: [
                                                Container(
                                                  height: 6,
                                                  decoration: BoxDecoration(
                                                    color: Colors.grey.shade200,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          10,
                                                        ),
                                                  ),
                                                ),
                                                FractionallySizedBox(
                                                  widthFactor: percentage,
                                                  child: Container(
                                                    height: 6,
                                                    decoration: BoxDecoration(
                                                      gradient:
                                                          const LinearGradient(
                                                            colors: [
                                                              Colors
                                                                  .orangeAccent,
                                                              Colors.deepOrange,
                                                            ],
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // WIDGET BANTU: BUAT SEL TABEL (CELL) HORIZONTAL
  // ===========================================================================
  Widget _buildTableCell(
    String text,
    double width, {
    bool isHeader = false,
    Color? color,
    Alignment alignment = Alignment.centerRight,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      alignment: alignment,
      child: Text(
        text,
        style: TextStyle(
          fontWeight: isHeader ? FontWeight.bold : FontWeight.w800,
          fontSize: 11,
          color: color ?? (isHeader ? Colors.white : Colors.black87),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  // ===========================================================================
  // 3. HALAMAN TAB PENGELUARAN & KEUANGAN (DIPERBAIKI)
  // ===========================================================================
  Widget _buildPengeluaranTab() {
    return Column(
      children: [
        // --- FILTER TAHUN & BULAN PENGELUARAN ---
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  height: 35,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      style: const TextStyle(
                        color: AppColors.textBlack,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      value: _expenseSelectedMonth,
                      items: List.generate(13, (index) {
                        return DropdownMenuItem(
                          value: index,
                          child: Text(_namaBulan[index]),
                        );
                      }),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _expenseSelectedMonth = val);
                        }
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                height: 35,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    style: const TextStyle(
                      color: AppColors.textBlack,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    value: _expenseSelectedYear,
                    items: List.generate(5, (index) {
                      int year = DateTime.now().year - index + 1;
                      return DropdownMenuItem(
                        value: year,
                        child: Text(year.toString()),
                      );
                    }),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _expenseSelectedYear = val);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),

        // --- BODY DASHBOARD PENGELUARAN ---
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('transaksi')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(
                  child: Text(
                    'Belum ada data transaksi.',
                    style: TextStyle(color: Colors.white70),
                  ),
                );
              }

              // Data Tabel
              int breakdownCount = _expenseSelectedMonth == 0 ? 12 : 5;
              List<int> profitBreakdown = List.filled(breakdownCount, 0);

              // Data Rincian Pengeluaran
              List<Map<String, int>> expenseBreakdown = List.generate(
                breakdownCount,
                (_) => {
                  'Modal Usaha': 0,
                  'Kantong Pribadi': 0,
                  'Penggajian': 0,
                  'Lain-lain': 0,
                },
              );

              Map<String, int> pieExpenseData = {
                'Modal Usaha': 0,
                'Kantong Pribadi': 0,
                'Penggajian': 0,
                'Lain-lain': 0,
              };

              // Helper get week
              int getWeekOfMonth(int day) {
                if (day <= 7) return 0;
                if (day <= 14) return 1;
                if (day <= 21) return 2;
                if (day <= 28) return 3;
                return 4;
              }

              for (var doc in snapshot.data!.docs) {
                var data = doc.data() as Map<String, dynamic>;
                String jenis = (data['jenis'] ?? '').toString();
                Timestamp? waktu = data['waktu'];
                DateTime? date = waktu?.toDate();

                if (date == null || date.year != _expenseSelectedYear) continue;
                if (_expenseSelectedMonth != 0 &&
                    date.month != _expenseSelectedMonth) {
                  continue;
                }

                if (jenis == 'Tarik Saldo') {
                  int nominal = data['nominal'] ?? 0;
                  String jp = (data['jenis_pengeluaran'] ?? 'Lain-lain')
                      .toString();

                  if (!pieExpenseData.containsKey(jp)) jp = 'Lain-lain';

                  pieExpenseData[jp] = (pieExpenseData[jp] ?? 0) + nominal;

                  int periodIndex = _expenseSelectedMonth == 0
                      ? date.month - 1
                      : getWeekOfMonth(date.day);
                  expenseBreakdown[periodIndex][jp] =
                      (expenseBreakdown[periodIndex][jp] ?? 0) + nominal;
                } else if (jenis != 'Isi Saldo' && jenis != 'Transfer Saldo') {
                  int profit = data['biaya_admin'] ?? 0;
                  if (profit > 0) {
                    if (_expenseSelectedMonth == 0) {
                      profitBreakdown[date.month - 1] += profit;
                    } else {
                      profitBreakdown[getWeekOfMonth(date.day)] += profit;
                    }
                  }
                }
              }

              int maxBreakdownVal = 1;
              for (int i = 0; i < breakdownCount; i++) {
                int periodTotalExp = expenseBreakdown[i].values.fold(
                  0,
                  (a, b) => a + b,
                );
                if (profitBreakdown[i] > maxBreakdownVal) {
                  maxBreakdownVal = profitBreakdown[i];
                }
                if (periodTotalExp > maxBreakdownVal) {
                  maxBreakdownVal = periodTotalExp;
                }
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    // PIE CHART: PENGELUARAN
                    _buildPieChartCard(
                      title: 'Alokasi Pengeluaran / Tarik Saldo',
                      subtitle: _expenseSelectedMonth == 0
                          ? 'Tahun $_expenseSelectedYear'
                          : '${_namaBulan[_expenseSelectedMonth]} $_expenseSelectedYear',
                      dataMap: pieExpenseData,
                      colors: [
                        Colors.blueAccent,
                        Colors.redAccent,
                        Colors.orangeAccent,
                        Colors.grey,
                      ],
                    ),
                    const SizedBox(height: 16),

                    // KARTU BAR CHART PROFIT VS PENGELUARAN
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Grafik Profit vs Pengeluaran',
                            style: TextStyle(
                              color: AppColors.textBlack,
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            _expenseSelectedMonth == 0
                                ? 'Tahun $_expenseSelectedYear'
                                : '${_namaBulan[_expenseSelectedMonth]} $_expenseSelectedYear',
                            style: const TextStyle(
                              color: Colors.grey,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                width: 12,
                                height: 12,
                                decoration: const BoxDecoration(
                                  color: AppColors.success,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Profit',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Container(
                                width: 12,
                                height: 12,
                                decoration: const BoxDecoration(
                                  color: Colors.redAccent,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Text(
                                'Pengeluaran',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          SizedBox(
                            height: 120,
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                double chartHeight = constraints.maxHeight - 20;

                                return ListView.builder(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: breakdownCount,
                                  itemBuilder: (context, index) {
                                    int pProfit = profitBreakdown[index];
                                    int pPengeluaran = expenseBreakdown[index]
                                        .values
                                        .fold(0, (a, b) => a + b);

                                    double barProfHeight =
                                        (pProfit / maxBreakdownVal) *
                                        chartHeight;
                                    double barPengHeight =
                                        (pPengeluaran / maxBreakdownVal) *
                                        chartHeight;

                                    if (pProfit > 0 && barProfHeight < 4) {
                                      barProfHeight = 4;
                                    }
                                    if (pPengeluaran > 0 && barPengHeight < 4) {
                                      barPengHeight = 4;
                                    }

                                    String labelBottom =
                                        _expenseSelectedMonth == 0
                                        ? _namaBulan[index + 1].substring(0, 3)
                                        : 'Mg ${index + 1}';

                                    return Container(
                                      width: 45,
                                      margin: const EdgeInsets.only(right: 8),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Tooltip(
                                                message:
                                                    'Profit: ${AppFormatters.formatRupiah(pProfit)}',
                                                child: AnimatedContainer(
                                                  duration: const Duration(
                                                    milliseconds: 400,
                                                  ),
                                                  height: barProfHeight,
                                                  width: 12,
                                                  decoration: const BoxDecoration(
                                                    color: AppColors.success,
                                                    borderRadius:
                                                        BorderRadius.vertical(
                                                          top: Radius.circular(
                                                            4,
                                                          ),
                                                        ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              Tooltip(
                                                message:
                                                    'Pengeluaran: ${AppFormatters.formatRupiah(pPengeluaran)}',
                                                child: AnimatedContainer(
                                                  duration: const Duration(
                                                    milliseconds: 400,
                                                  ),
                                                  height: barPengHeight,
                                                  width: 12,
                                                  decoration: const BoxDecoration(
                                                    color: Colors.redAccent,
                                                    borderRadius:
                                                        BorderRadius.vertical(
                                                          top: Radius.circular(
                                                            4,
                                                          ),
                                                        ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            labelBottom,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.grey,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // TABEL RINCIAN PROFIT VS PENGELUARAN KHUSUS (DENGAN HORIZONTAL SCROLL)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // HEADER TABEL DENGAN TOMBOL PDF AKTIF
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Tabel Rincian Keuangan',
                                style: TextStyle(
                                  color: AppColors.textBlack,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 14,
                                ),
                              ),
                              InkWell(
                                onTap: () {
                                  _exportPengeluaranPDF(
                                    year: _expenseSelectedYear,
                                    month: _expenseSelectedMonth,
                                    profitList: profitBreakdown,
                                    expenseList: expenseBreakdown,
                                    totalExpenseMap: pieExpenseData,
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.redAccent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.picture_as_pdf,
                                        color: Colors.white,
                                        size: 14,
                                      ),
                                      SizedBox(width: 4),
                                      Text(
                                        'PDF',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),

                          // TABEL HORIZONTAL
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // BARIS HEADER TABEL
                                Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      _buildTableCell(
                                        'Periode',
                                        85,
                                        isHeader: true,
                                        alignment: Alignment.centerLeft,
                                      ),
                                      _buildTableCell(
                                        'Profit',
                                        85,
                                        isHeader: true,
                                      ),
                                      _buildTableCell(
                                        'Modal Usaha',
                                        85,
                                        isHeader: true,
                                      ),
                                      _buildTableCell(
                                        'Pribadi',
                                        85,
                                        isHeader: true,
                                      ),
                                      _buildTableCell(
                                        'Gaji',
                                        85,
                                        isHeader: true,
                                      ),
                                      _buildTableCell(
                                        'Lain-lain',
                                        85,
                                        isHeader: true,
                                      ),
                                      _buildTableCell(
                                        'Bersih',
                                        85,
                                        isHeader: true,
                                      ),
                                    ],
                                  ),
                                ),

                                // BARIS DATA TABEL
                                ...List.generate(breakdownCount, (index) {
                                  int pProfit = profitBreakdown[index];
                                  int pModal =
                                      expenseBreakdown[index]['Modal Usaha']!;
                                  int pPribadi =
                                      expenseBreakdown[index]['Kantong Pribadi']!;
                                  int pGaji =
                                      expenseBreakdown[index]['Penggajian']!;
                                  int pLain =
                                      expenseBreakdown[index]['Lain-lain']!;

                                  int pTotalKeluar =
                                      pModal + pPribadi + pGaji + pLain;
                                  int pBersih = pProfit - pTotalKeluar;

                                  // Jika sama sekali tidak ada aktivitas di periode tersebut, lewati baris
                                  if (pProfit == 0 && pTotalKeluar == 0) {
                                    return const SizedBox();
                                  }

                                  String labelPeriod =
                                      _expenseSelectedMonth == 0
                                      ? _namaBulan[index + 1]
                                      : 'Minggu ${index + 1}';

                                  return Container(
                                    decoration: BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color: Colors.grey.shade200,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        _buildTableCell(
                                          labelPeriod,
                                          85,
                                          alignment: Alignment.centerLeft,
                                          color: Colors.black87,
                                        ),
                                        _buildTableCell(
                                          AppFormatters.formatRupiahSingkat(
                                            pProfit,
                                          ).replaceAll('Rp ', ''),
                                          85,
                                          color: AppColors.success,
                                        ),
                                        _buildTableCell(
                                          AppFormatters.formatRupiahSingkat(
                                            pModal,
                                          ).replaceAll('Rp ', ''),
                                          85,
                                          color: Colors.blue,
                                        ),
                                        _buildTableCell(
                                          AppFormatters.formatRupiahSingkat(
                                            pPribadi,
                                          ).replaceAll('Rp ', ''),
                                          85,
                                          color: Colors.redAccent,
                                        ),
                                        _buildTableCell(
                                          AppFormatters.formatRupiahSingkat(
                                            pGaji,
                                          ).replaceAll('Rp ', ''),
                                          85,
                                          color: Colors.orangeAccent,
                                        ),
                                        _buildTableCell(
                                          AppFormatters.formatRupiahSingkat(
                                            pLain,
                                          ).replaceAll('Rp ', ''),
                                          85,
                                          color: Colors.grey[700],
                                        ),
                                        _buildTableCell(
                                          AppFormatters.formatRupiahSingkat(
                                            pBersih,
                                          ).replaceAll('Rp ', ''),
                                          85,
                                          color: pBersih < 0
                                              ? Colors.red
                                              : Colors.blueAccent,
                                        ),
                                      ],
                                    ),
                                  );
                                }),

                                // BARIS TOTAL BAWAH
                                Builder(
                                  builder: (context) {
                                    int tProfit = profitBreakdown.fold(
                                      0,
                                      (a, b) => a + b,
                                    );
                                    int tModal = pieExpenseData['Modal Usaha']!;
                                    int tPribadi =
                                        pieExpenseData['Kantong Pribadi']!;
                                    int tGaji = pieExpenseData['Penggajian']!;
                                    int tLain = pieExpenseData['Lain-lain']!;
                                    int tKeluar =
                                        tModal + tPribadi + tGaji + tLain;
                                    int tBersih = tProfit - tKeluar;

                                    return Container(
                                      margin: const EdgeInsets.only(top: 8),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade100,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        children: [
                                          _buildTableCell(
                                            'TOTAL',
                                            85,
                                            alignment: Alignment.centerLeft,
                                            color: Colors.black,
                                          ),
                                          _buildTableCell(
                                            AppFormatters.formatRupiahSingkat(
                                              tProfit,
                                            ).replaceAll('Rp ', ''),
                                            85,
                                            color: AppColors.success,
                                          ),
                                          _buildTableCell(
                                            AppFormatters.formatRupiahSingkat(
                                              tModal,
                                            ).replaceAll('Rp ', ''),
                                            85,
                                            color: Colors.blue,
                                          ),
                                          _buildTableCell(
                                            AppFormatters.formatRupiahSingkat(
                                              tPribadi,
                                            ).replaceAll('Rp ', ''),
                                            85,
                                            color: Colors.redAccent,
                                          ),
                                          _buildTableCell(
                                            AppFormatters.formatRupiahSingkat(
                                              tGaji,
                                            ).replaceAll('Rp ', ''),
                                            85,
                                            color: Colors.orangeAccent,
                                          ),
                                          _buildTableCell(
                                            AppFormatters.formatRupiahSingkat(
                                              tLain,
                                            ).replaceAll('Rp ', ''),
                                            85,
                                            color: Colors.grey[700],
                                          ),
                                          _buildTableCell(
                                            AppFormatters.formatRupiahSingkat(
                                              tBersih,
                                            ).replaceAll('Rp ', ''),
                                            85,
                                            color: tBersih < 0
                                                ? Colors.red
                                                : Colors.blueAccent,
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 40),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // --- WIDGET BANTU: KARTU PIE CHART ---
  Widget _buildPieChartCard({
    required String title,
    required String subtitle,
    required Map<String, int> dataMap,
    required List<Color> colors,
  }) {
    int total = dataMap.values.fold(0, (acc, val) => acc + val);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textBlack,
              fontWeight: FontWeight.w900,
              fontSize: 14,
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),

          if (total == 0)
            const SizedBox(
              height: 100,
              child: Center(
                child: Text(
                  'Tidak ada data pada periode ini.',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            Row(
              children: [
                // Gambar Lingkaran
                SizedBox(
                  width: 100,
                  height: 100,
                  child: CustomPaint(
                    painter: _SimplePieChartPainter(
                      values: dataMap.values.toList(),
                      colors: colors,
                      total: total,
                    ),
                  ),
                ),
                const SizedBox(width: 20),
                // Keterangan Legend
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: List.generate(dataMap.length, (index) {
                      String key = dataMap.keys.elementAt(index);
                      int val = dataMap.values.elementAt(index);
                      double pct = (val / total) * 100;

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8.0),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: colors[index],
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                key,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${pct.toStringAsFixed(1)}%',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: Colors.black,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 4. HALAMAN TAB EKSPOR TRANSAKSI (DIPERBAIKI DENGAN PDF AKTIF)
  // ===========================================================================
  String _formatDate(DateTime date) {
    String d = date.day.toString().padLeft(2, '0');
    String m = date.month.toString().padLeft(2, '0');
    String y = date.year.toString();
    String hr = date.hour.toString().padLeft(2, '0');
    String min = date.minute.toString().padLeft(2, '0');
    return '$d/$m/$y\n$hr:$min';
  }

  Widget _buildEksporTab() {
    return Column(
      children: [
        // --- FILTER TAHUN & BULAN EKSPOR ---
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  height: 35,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      isExpanded: true,
                      style: const TextStyle(
                        color: AppColors.textBlack,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      value: _exportSelectedMonth,
                      items: List.generate(13, (index) {
                        return DropdownMenuItem(
                          value: index,
                          child: Text(_namaBulan[index]),
                        );
                      }),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _exportSelectedMonth = val);
                        }
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                height: 35,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    style: const TextStyle(
                      color: AppColors.textBlack,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                    value: _exportSelectedYear,
                    items: List.generate(5, (index) {
                      int year = DateTime.now().year - index + 1;
                      return DropdownMenuItem(
                        value: year,
                        child: Text(year.toString()),
                      );
                    }),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _exportSelectedYear = val);
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),

        // --- TOMBOL EKSPOR PDF AKTIF ---
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(
                    Icons.picture_as_pdf,
                    color: Colors.white,
                    size: 18,
                  ),
                  label: const Text(
                    'Ekspor PDF',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () {
                    _exportTransaksiPDF(
                      year: _exportSelectedYear,
                      month: _exportSelectedMonth,
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(
                    Icons.table_chart,
                    color: Colors.white,
                    size: 18,
                  ),
                  label: const Text(
                    'Ekspor Excel',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () {
                    NotificationHelper.showToast(context, 
                          'Fitur Ekspor Excel sedang dalam pengembangan.', isError: true);
                  },
                ),
              ),
            ],
          ),
        ),

        // --- TABEL TRANSAKSI ---
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 5,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15),
              child: Builder(
                builder: (context) {
                  DateTime startFilter = _exportSelectedMonth == 0
                      ? DateTime(_exportSelectedYear, 1, 1)
                      : DateTime(_exportSelectedYear, _exportSelectedMonth, 1);
                  DateTime endFilter = _exportSelectedMonth == 0
                      ? DateTime(_exportSelectedYear + 1, 1, 1)
                      : DateTime(
                          _exportSelectedYear,
                          _exportSelectedMonth + 1,
                          1,
                        );

                  return StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('transaksi')
                        .where('waktu', isGreaterThanOrEqualTo: startFilter)
                        .where('waktu', isLessThan: endFilter)
                        .orderBy('waktu', descending: true)
                        .snapshots(),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.primary,
                          ),
                        );
                      }

                      if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                        return const Center(
                          child: Text(
                            'Tidak ada transaksi di periode ini.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        );
                      }

                      var docs = snapshot.data!.docs;

                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: SingleChildScrollView(
                          scrollDirection: Axis.vertical,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // HEADER TABEL
                              Container(
                                color: AppColors.primary,
                                child: Row(
                                  children: [
                                    _buildTableCell(
                                      'Waktu',
                                      90,
                                      isHeader: true,
                                      alignment: Alignment.centerLeft,
                                    ),
                                    _buildTableCell(
                                      'Jenis Transaksi',
                                      130,
                                      isHeader: true,
                                      alignment: Alignment.centerLeft,
                                    ),
                                    _buildTableCell(
                                      'Keterangan',
                                      180,
                                      isHeader: true,
                                      alignment: Alignment.centerLeft,
                                    ),
                                    _buildTableCell(
                                      'Nominal',
                                      90,
                                      isHeader: true,
                                      alignment: Alignment.centerRight,
                                    ),
                                    _buildTableCell(
                                      'Profit',
                                      80,
                                      isHeader: true,
                                      alignment: Alignment.centerRight,
                                    ),
                                  ],
                                ),
                              ),
                              // DATA TABEL
                              ...List.generate(docs.length, (index) {
                                var data =
                                    docs[index].data() as Map<String, dynamic>;

                                Timestamp? wkt = data['waktu'];
                                String dateStr = wkt != null
                                    ? _formatDate(wkt.toDate())
                                    : '-';

                                String jenis = (data['jenis'] ?? '').toString();
                                int nominal = data['nominal'] ?? 0;
                                int profit = data['biaya_admin'] ?? 0;

                                String detTujuan = (data['detail_tujuan'] ?? '')
                                    .toString();
                                String detPengirim =
                                    (data['detail_pengirim'] ?? '').toString();
                                String ket = detTujuan != '-'
                                    ? detTujuan
                                    : (detPengirim != '-' ? detPengirim : '-');

                                Color rowColor = index % 2 == 0
                                    ? Colors.white
                                    : Colors.grey.shade50;

                                return Container(
                                  color: rowColor,
                                  child: Row(
                                    children: [
                                      _buildTableCell(
                                        dateStr,
                                        90,
                                        alignment: Alignment.centerLeft,
                                      ),
                                      _buildTableCell(
                                        jenis,
                                        130,
                                        alignment: Alignment.centerLeft,
                                        color: Colors.blueGrey,
                                      ),
                                      _buildTableCell(
                                        ket,
                                        180,
                                        alignment: Alignment.centerLeft,
                                      ),
                                      _buildTableCell(
                                        AppFormatters.formatRupiahSingkat(
                                          nominal,
                                        ).replaceAll('Rp ', ''),
                                        90,
                                        color: AppColors.textBlack,
                                      ),
                                      _buildTableCell(
                                        AppFormatters.formatRupiahSingkat(
                                          profit,
                                        ).replaceAll('Rp ', ''),
                                        80,
                                        color: AppColors.success,
                                      ),
                                    ],
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      // --- BAGIAN 1: HEADER ---
      appBar: AppBar(
        backgroundColor: AppColors.maroon,
        title: const Text(
          'Laporan Keuangan & Profit',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.3),
      ),

      // --- BAGIAN 2: BODY (Dinamis Sesuai Fungsi Switch) ---
      // PERBAIKAN: Dibungkus dengan LayoutBuilder & ResponsiveHelper agar rapi di Desktop
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/textures/pink_textured_bg.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Center(
                child: SizedBox(
                  width: ResponsiveHelper.getMaxContentWidth(
                    constraints.maxWidth,
                  ),
                  child: _buildBody(),
                ),
              );
            },
          ),
        ),
      ),

      // --- BAGIAN 3: FOOTER NAVIGATION BAR ---
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: AppColors.primary,
          selectedItemColor: Colors.white,
          unselectedItemColor: Colors.white.withValues(alpha: 0.4),
          showSelectedLabels: false,
          showUnselectedLabels: false,
          iconSize: 28,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.bar_chart),
              label: 'Grafik',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.point_of_sale),
              label: 'Sales',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.money_off),
              label: 'Pengeluaran',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.description),
              label: 'Ekspor',
            ),
          ],
        ),
      ),
    );
  }
}

// ===========================================================================
// KELAS BANTUAN: PENGGAMBAR PIE CHART CUSTOM (TANPA PACKAGE EXTERNAL)
// ===========================================================================
class _SimplePieChartPainter extends CustomPainter {
  final List<int> values;
  final List<Color> colors;
  final int total;

  _SimplePieChartPainter({
    required this.values,
    required this.colors,
    required this.total,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (total == 0) return;

    double startAngle = -pi / 2;
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);

    for (int i = 0; i < values.length; i++) {
      if (values[i] == 0) continue;

      final sweepAngle = (values[i] / total) * 2 * pi;
      final paint = Paint()
        ..color = colors[i % colors.length]
        ..style = PaintingStyle.fill;

      canvas.drawArc(rect, startAngle, sweepAngle, true, paint);
      startAngle += sweepAngle;
    }

    // Membuat lingkaran putih di tengah (Donut Chart Style)
    final centerPaint = Paint()..color = Colors.white;
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      size.width / 3.5,
      centerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}


