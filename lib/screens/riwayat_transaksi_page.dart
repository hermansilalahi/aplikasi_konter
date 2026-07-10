import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:simple_barcode_scanner/simple_barcode_scanner.dart';
import 'struk_dialog.dart';
import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../core/responsive_helper.dart';

class RiwayatTransaksiPage extends StatefulWidget {
  const RiwayatTransaksiPage({super.key});

  @override
  State<RiwayatTransaksiPage> createState() => _RiwayatTransaksiPageState();
}

class _RiwayatTransaksiPageState extends State<RiwayatTransaksiPage> {
  late DateTime _startDate;
  late DateTime _endDate;

  bool _isSearching = false;
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  final List<String> _namaBulan = [
    '',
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

  @override
  void initState() {
    super.initState();
    DateTime now = DateTime.now();
    _startDate = DateTime(now.year, now.month, 1);
    _endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<DateTime> _generateMonths() {
    List<DateTime> months = [];
    DateTime now = DateTime.now();
    for (int i = 0; i < 12; i++) {
      months.add(DateTime(now.year, now.month - i, 1));
    }
    DateTime currentStartMonth = DateTime(_startDate.year, _startDate.month, 1);
    if (!months.any((d) => d.isAtSameMomentAs(currentStartMonth))) {
      months.insert(0, currentStartMonth);
    }
    return months;
  }

  Future<void> _selectDateRange(BuildContext context) async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primary,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
            scaffoldBackgroundColor: Colors.white,
            dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _startDate = DateTime(
          picked.start.year,
          picked.start.month,
          picked.start.day,
          0,
          0,
          0,
        );
        _endDate = DateTime(
          picked.end.year,
          picked.end.month,
          picked.end.day,
          23,
          59,
          59,
        );
      });
    }
  }

  Future<void> _scanBarcode() async {
    String? res = await SimpleBarcodeScanner.scanBarcode(
      context,
      barcodeAppBar: const BarcodeAppBar(
        appBarTitle: 'Scan Barcode / No. Ref',
        centerTitle: true,
        enableBackButton: true,
        backButtonIcon: Icon(Icons.arrow_back),
      ),
      isShowFlashIcon: true,
      delayMillis: 500,
      cameraFace: CameraFace.back,
    );

    if (!mounted) return;

    if (res is String && res != '-1' && res.isNotEmpty) {
      setState(() {
        _isSearching = true;
        _searchQuery = res.toLowerCase();
        _searchController.text = res;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.maroon,
      appBar: AppBar(
        title: const Text(
          'Riwayat Transaksi',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.primary,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Center(
            child: SizedBox(
              width: ResponsiveHelper.getMaxContentWidth(constraints.maxWidth),
              child: Column(
        children: [
          Container(
            color: AppColors.primary,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              children: [
                _isSearching
                    ? Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 40,
                              child: TextField(
                                controller: _searchController,
                                autofocus: true,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                                onChanged: (value) {
                                  setState(() {
                                    _searchQuery = value.toLowerCase();
                                  });
                                },
                                decoration: InputDecoration(
                                  hintText: 'Cari nama, ref, barang...',
                                  hintStyle: const TextStyle(
                                    color: Colors.grey,
                                  ),
                                  filled: true,
                                  fillColor: Colors.white,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(20),
                                    borderSide: BorderSide.none,
                                  ),
                                  suffixIcon: IconButton(
                                    icon: const Icon(
                                      Icons.close,
                                      color: Colors.grey,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        _searchController.clear();
                                        _searchQuery = '';
                                        _isSearching = false;
                                      });
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            decoration: const BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                            ),
                            child: IconButton(
                              icon: const Icon(
                                Icons.qr_code_scanner,
                                color: AppColors.primary,
                                size: 20,
                              ),
                              onPressed: _scanBarcode,
                              tooltip: 'Scan Barcode',
                            ),
                          ),
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Data Transaksi',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              letterSpacing: 1,
                            ),
                          ),
                          Row(
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.search,
                                  color: Colors.white,
                                ),
                                onPressed: () =>
                                    setState(() => _isSearching = true),
                                tooltip: 'Cari Transaksi',
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.qr_code_scanner,
                                  color: Colors.white,
                                ),
                                onPressed: _scanBarcode,
                                tooltip: 'Scan Barcode',
                              ),
                            ],
                          ),
                        ],
                      ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<DateTime>(
                            dropdownColor: AppColors.primary,
                            isExpanded: true,
                            icon: const Icon(
                              Icons.arrow_drop_down,
                              color: Colors.white,
                            ),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                            value: DateTime(
                              _startDate.year,
                              _startDate.month,
                              1,
                            ),
                            items: _generateMonths().map((dt) {
                              return DropdownMenuItem(
                                value: dt,
                                child: Text(
                                  '${_namaBulan[dt.month]} ${dt.year}',
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _startDate = val;
                                  _endDate = DateTime(
                                    val.year,
                                    val.month + 1,
                                    0,
                                    23,
                                    59,
                                    59,
                                  );
                                });
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: GestureDetector(
                        onTap: () => _selectDateRange(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.date_range,
                                color: AppColors.primary,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${DateFormat('dd/MM').format(_startDate)} - ${DateFormat('dd/MM').format(_endDate)}',
                                  style: const TextStyle(
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('transaksi')
                  .where('waktu', isGreaterThanOrEqualTo: _startDate)
                  .where('waktu', isLessThanOrEqualTo: _endDate)
                  .orderBy('waktu', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.receipt_long,
                          size: 60,
                          color: Colors.white.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Tidak ada transaksi di periode ini',
                          style: TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  );
                }

                var docs = snapshot.data!.docs.where((doc) {
                  var data = doc.data() as Map<String, dynamic>;
                  String jenisAsli = (data['jenis'] ?? '').toString();
                  String detailTujuan = (data['detail_tujuan'] ?? '')
                      .toString()
                      .toLowerCase();

                  if (jenisAsli == 'Isi Saldo' &&
                      detailTujuan.contains('transfer dari')) {
                    return false;
                  }
                  return true;
                }).toList();

                if (_searchQuery.isNotEmpty) {
                  docs = docs.where((doc) {
                    var data = doc.data() as Map<String, dynamic>;
                    String jenis = (data['jenis'] ?? '')
                        .toString()
                        .toLowerCase();
                    String ref = doc.id.toLowerCase();
                    String detail1 = (data['rekening_sumber'] ?? '')
                        .toString()
                        .toLowerCase();
                    String detail2 = (data['detail_tujuan'] ?? '')
                        .toString()
                        .toLowerCase();
                    String detail3 = (data['rekening_tujuan'] ?? '')
                        .toString()
                        .toLowerCase();
                    String detail4 = (data['detail_pengirim'] ?? '')
                        .toString()
                        .toLowerCase();

                    return jenis.contains(_searchQuery) ||
                        ref.contains(_searchQuery) ||
                        detail1.contains(_searchQuery) ||
                        detail2.contains(_searchQuery) ||
                        detail3.contains(_searchQuery) ||
                        detail4.contains(_searchQuery) ||
                        _searchQuery.contains('transfer');
                  }).toList();
                }

                if (docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'Data pencarian tidak ditemukan',
                      style: TextStyle(color: Colors.white),
                    ),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    var doc = docs[index];
                    var data = doc.data() as Map<String, dynamic>;

                    String jenisAsli = data['jenis'] ?? 'Unknown';
                    int nominalRaw = data['nominal'] ?? 0;
                    int biayaAdmin = data['biaya_admin'] ?? 0;
                    Timestamp? waktu = data['waktu'];
                    int? sisaSaldoTersimpan = data['sisa_saldo'];
                    int? cashierSaldoTersimpan = data['cashier_saldo'];
                    String providerTersimpan = data['provider'] ?? '';
                    String trxId = doc.id;

                    String detailPengirim = (data['detail_pengirim'] ?? '')
                        .toString();
                    String detailTujuan = (data['detail_tujuan'] ?? '')
                        .toString();

                    bool isTransfer =
                        jenisAsli == 'Tarik Saldo' &&
                        detailPengirim.toLowerCase().contains('transfer ke');

                    // Teks yang akan ditampilkan pada Badge/Label
                    String badgeText = isTransfer
                        ? 'Transfer Saldo'
                        : jenisAsli;

                    int nominalTampil = nominalRaw;

                    String dateStr = waktu != null
                        ? DateFormat('dd MMM â€¢ HH:mm').format(waktu.toDate())
                        : '-';

                    String labelAtas = '';
                    String nilaiAtas = '';
                    String labelBawah = '';
                    String nilaiBawah = '';

                    Color? cardBgColor;
                    Gradient? cardGradient;

                    Color badgeBgColor = Colors.white;
                    Color badgeTextColor = Colors.black;

                    // --- LOGIKA PEMBACAAN DATABASE & TEMA WARNA KARTU ---
                    if (isTransfer) {
                      cardGradient = LinearGradient(
                        colors: [Colors.blue.shade100, Colors.red.shade100],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      );
                      badgeBgColor = Colors.white.withValues(alpha: 0.8);
                      badgeTextColor = Colors.deepPurple.shade900;

                      // STRUKTUR LABEL BARU KHUSUS TRANSFER
                      labelAtas = 'Masuk ke';
                      nilaiAtas = data['rekening_tujuan'] ?? '-';
                      labelBawah = 'Keluar dari';
                      nilaiBawah = data['rekening_sumber'] ?? '-';
                    } else if (jenisAsli == 'Tarik Saldo' ||
                        jenisAsli == 'Isi Saldo') {
                      cardGradient = LinearGradient(
                        colors: [
                          Colors.red.shade100,
                          Colors.orange.shade100,
                          Colors.green.shade100,
                          Colors.blue.shade100,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      );
                      badgeBgColor = Colors.white.withValues(alpha: 0.7);
                      badgeTextColor = Colors.black87;

                      if (jenisAsli == 'Tarik Saldo') {
                        labelAtas = 'Keluar dari';
                        nilaiAtas = data['rekening_sumber'] ?? '-';
                        labelBawah = 'Keterangan';
                        nilaiBawah = detailPengirim;
                      } else {
                        labelAtas = 'Masuk ke';
                        nilaiAtas = data['rekening_tujuan'] ?? '-';
                        labelBawah = 'Keterangan';
                        nilaiBawah = detailTujuan;
                      }
                    } else if (jenisAsli == 'Setor Tunai') {
                      labelAtas = 'Keluar dari';
                      nilaiAtas = data['rekening_sumber'] ?? '-';
                      labelBawah = 'Masuk ke';
                      nilaiBawah = data['detail_tujuan'] ?? '-';
                      cardBgColor = Colors.pink.shade50;
                      badgeBgColor = Colors.pink.shade200;
                      badgeTextColor = Colors.pink.shade900;
                    } else if (jenisAsli.contains('Pembayaran') ||
                        jenisAsli.contains('Pulsa')) {
                      labelAtas = 'Keluar dari';
                      nilaiAtas = data['rekening_sumber'] ?? '-';
                      labelBawah = 'Tujuan';
                      nilaiBawah = data['detail_tujuan'] ?? '-';
                      cardBgColor = Colors.orange.shade50;
                      badgeBgColor = Colors.orange.shade200;
                      badgeTextColor = Colors.orange.shade900;
                    } else if (jenisAsli == 'Penjualan Produk') {
                      labelAtas = 'Pembayaran';
                      String rek = data['rekening_sumber'] ?? '-';
                      nilaiAtas = rek.toUpperCase() == 'LACI' ? 'CASH' : rek;

                      labelBawah = 'Barang';
                      nilaiBawah = data['detail_tujuan'] ?? '-';
                      cardBgColor = Colors.lightBlue.shade50;
                      badgeBgColor = Colors.lightBlue.shade200;
                      badgeTextColor = Colors.lightBlue.shade900;

                      nominalTampil = nominalRaw + biayaAdmin;
                    } else {
                      labelAtas = 'Masuk ke';
                      nilaiAtas = data['rekening_tujuan'] ?? '-';
                      labelBawah = 'Dari';
                      nilaiBawah = detailPengirim;
                      cardBgColor = Colors.green.shade50;
                      badgeBgColor = Colors.green.shade200;
                      badgeTextColor = Colors.green.shade900;
                    }

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Container(
                        decoration: BoxDecoration(
                          color: cardBgColor,
                          gradient: cardGradient,
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeBgColor,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    badgeText,
                                    style: TextStyle(
                                      color: badgeTextColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                Text(
                                  dateStr,
                                  style: const TextStyle(
                                    color: Colors.black54,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppFormatters.formatRupiah(nominalTampil),
                                      style: const TextStyle(
                                        color: Colors.black87,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'No.Ref: $trxId',
                                      style: const TextStyle(
                                        color: Colors.black54,
                                        fontSize: 11,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                ),
                                GestureDetector(
                                  onTap: () {
                                    showReceiptPopup(
                                      context,
                                      nominalTampil,
                                      nilaiAtas,
                                      nilaiBawah,
                                      transactionTime: waktu?.toDate(),
                                      jenisTransaksi: isTransfer
                                          ? 'Transfer Saldo'
                                          : jenisAsli,
                                      sisaSaldo: sisaSaldoTersimpan,
                                      saldoCash: cashierSaldoTersimpan,
                                      idTransaksi: trxId,
                                      providerName: providerTersimpan,
                                    );
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.print,
                                      color: Colors.white,
                                      size: 22,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(
                              color: Colors.black12,
                              height: 24,
                              thickness: 1,
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        labelAtas,
                                        style: const TextStyle(
                                          color: Colors.black54,
                                          fontSize: 11,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        nilaiAtas,
                                        style: const TextStyle(
                                          color: Colors.black87,
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        labelBawah,
                                        style: const TextStyle(
                                          color: Colors.black54,
                                          fontSize: 11,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        jenisAsli == 'Penjualan Produk'
                                            ? nilaiBawah.replaceAll(', ', '\n')
                                            : nilaiBawah,
                                        style: const TextStyle(
                                          color: Colors.black87,
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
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
          );
        },
      ),
    );
  }
}
