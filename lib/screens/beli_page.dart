import 'dart:async';
import 'dart:io'; // --- TAMBAHAN: Untuk mendeteksi OS Windows ---
import 'package:flutter/material.dart';
import '../core/notification_helper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:simple_barcode_scanner/simple_barcode_scanner.dart';
import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../widgets/custom_pill_toggle.dart';
import '../services/database_service.dart';
import 'struk_dialog.dart';

class BeliPage extends StatefulWidget {
  const BeliPage({super.key});

  @override
  State<BeliPage> createState() => _BeliPageState();
}

class _BeliPageState extends State<BeliPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final DatabaseService _dbService = DatabaseService();

  final TextEditingController _searchCtrl = TextEditingController();
  bool _isSearching = false;
  String _searchQuery = '';
  String _filterKategori = 'Semua';

  final List<Map<String, dynamic>> _cart = [];
  List<Map<String, dynamic>> dbProviderList = [];
  StreamSubscription<QuerySnapshot>? _providerSub;

  // Fokus Node untuk menjaga kursor tetap di form pencarian (Agar siap di-scan terus)
  final FocusNode _searchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _listenProvider();

    // Jika di Windows, kita otomatis mengaktifkan mode pencarian sejak awal
    // agar kasir bisa langsung tembak barcode fisik
    if (Platform.isWindows) {
      _isSearching = true;
    }
  }

  @override
  void dispose() {
    _providerSub?.cancel();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _listenProvider() {
    _providerSub = _firestore.collection('provider').snapshots().listen((
      snapshot,
    ) {
      List<Map<String, dynamic>> temp = [];
      for (var doc in snapshot.docs) {
        temp.add(doc.data());
      }
      if (mounted) setState(() => dbProviderList = temp);
    });
  }

  void _showLoadingDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          content: Row(
            children: [
              const CircularProgressIndicator(color: AppColors.primary),
              const SizedBox(width: 20),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // FUNGSI 1: SCAN MENGGUNAKAN KAMERA (KHUSUS HP ANDROID / IOS)
  // ===========================================================================
  Future<void> _scanBarcode() async {
    String? res = await SimpleBarcodeScanner.scanBarcode(
      context,
      barcodeAppBar: const BarcodeAppBar(
        appBarTitle: 'Scan Barcode Produk',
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
      _prosesTambahProdukDariBarcode(res);
    }
  }

  // ===========================================================================
  // FUNGSI 2: SCAN MENGGUNAKAN SCANNER FISIK (KHUSUS WINDOWS PC) & KAMERA
  // ===========================================================================
  Future<void> _prosesTambahProdukDariBarcode(String barcodeData) async {
    _showLoadingDialog('Mencari produk...');
    try {
      var doc = await _firestore.collection('produk').doc(barcodeData).get();
      if (!mounted) return;
      Navigator.pop(context); // Tutup loading

      if (doc.exists) {
        var data = doc.data() as Map<String, dynamic>;
        int stok = data['stok'] ?? 0;

        if (stok > 0) {
          _addToCart(doc);
          NotificationHelper.showToast(context, 'Produk berhasil ditambahkan ke keranjang!', isError: false);

          // Bersihkan textfield setelah berhasil scan fisik agar siap ditembak lagi
          if (Platform.isWindows) {
            _searchCtrl.clear();
            setState(() {
              _searchQuery = '';
            });
            // Kembalikan fokus ke kolom pencarian
            FocusScope.of(context).requestFocus(_searchFocusNode);
          }
        } else {
          NotificationHelper.showToast(context, 'Stok produk ini habis!', isError: true);
        }
      } else {
        NotificationHelper.showToast(context, 'Produk tidak ditemukan di database!', isError: true);
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      NotificationHelper.showToast(context, 'Gagal mencari produk: $e', isError: true);
    }
  }

  void _addToCart(DocumentSnapshot doc) {
    var data = doc.data() as Map<String, dynamic>;
    int stok = data['stok'] ?? 0;

    if (stok <= 0) {
      NotificationHelper.showToast(context, 'Stok produk ini habis!', isError: true);
      return;
    }

    int index = _cart.indexWhere((item) => item['id'] == doc.id);

    setState(() {
      if (index != -1) {
        if (_cart[index]['qty'] < stok) {
          _cart[index]['qty']++;
        } else {
          NotificationHelper.showToast(context, 'Maksimal stok tercapai!', isError: true);
        }
      } else {
        _cart.add({
          'id': doc.id,
          'nama': data['nama'] ?? 'Produk',
          'provider': data['provider'] ?? '',
          'kategori': data['kategori'] ?? '',
          'kuota': data['kuota'] ?? '',
          'harga_modal': data['harga_modal'] ?? 0,
          'harga_jual': data['harga_jual'] ?? data['harga'] ?? 0,
          'stok_asli': stok,
          'qty': 1,
        });
      }
    });
  }

  void _updateQty(int index, int delta) {
    setState(() {
      int newQty = _cart[index]['qty'] + delta;
      if (newQty > _cart[index]['stok_asli']) {
        NotificationHelper.showToast(context, 'Maksimal stok tercapai!', isError: true);
      } else if (newQty <= 0) {
        _cart.removeAt(index);
      } else {
        _cart[index]['qty'] = newQty;
      }
    });
  }

  int get _totalItems =>
      _cart.fold(0, (total, item) => total + (item['qty'] as int));
  int get _totalPrice => _cart.fold(
    0,
    (total, item) =>
        total + ((item['harga_jual'] as int) * (item['qty'] as int)),
  );
  int get _totalModal => _cart.fold(
    0,
    (total, item) =>
        total + ((item['harga_modal'] as int) * (item['qty'] as int)),
  );

  // ===========================================================================
  // --- FUNGSI DIALOG PEMBAYARAN ---
  // ===========================================================================
  void _showPaymentDialog() {
    String paymentMethod = 'CASH';
    TextEditingController cashCtrl = TextEditingController();
    String? selectedRekeningId;
    String selectedRekeningNama = '';

    showDialog(
      context: context,
      builder: (BuildContext sheetCtx) {
        return StatefulBuilder(
          builder: (context, setStatePayment) {
            int totalJual = _totalPrice;
            int uangPelanggan = cashCtrl.text.isEmpty
                ? totalJual
                : int.parse(cashCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''));
            int kembalian = uangPelanggan - totalJual;

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              backgroundColor: AppColors.card,
              child: Container(
                width: 450, // Batas Lebar Maksimal agar rapi di PC
                padding: const EdgeInsets.all(24),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'KONFIRMASI PEMBAYARAN',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 20),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.black12,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Column(
                          children: [
                            const Text(
                              'Total Tagihan',
                              style: TextStyle(color: Colors.white70),
                            ),
                            Text(
                              AppFormatters.formatRupiah(totalJual),
                              style: const TextStyle(
                                color: Colors.greenAccent,
                                fontSize: 26,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 25),

                      Row(
                        children: [
                          CustomPillToggle(
                            title: "CASH",
                            isSelected: paymentMethod == 'CASH',
                            onTap: () =>
                                setStatePayment(() => paymentMethod = 'CASH'),
                          ),
                          const SizedBox(width: 12),
                          CustomPillToggle(
                            title: "TRANSFER",
                            isSelected: paymentMethod == 'TRANSFER',
                            onTap: () => setStatePayment(
                              () => paymentMethod = 'TRANSFER',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      if (paymentMethod == 'CASH') ...[
                        const Text(
                          'Uang Pelanggan (Kosongkan jika uang pas)',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: cashCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            CurrencyInputFormatter(),
                          ],
                          onChanged: (val) => setStatePayment(() {}),
                          decoration: InputDecoration(
                            prefixText: 'Rp ',
                            prefixStyle: const TextStyle(
                              color: Colors.black,
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                            hintText: AppFormatters.formatRupiahSingkat(
                              totalJual,
                            ).replaceAll('Rp ', ''),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Kembalian:',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              kembalian < 0
                                  ? 'Uang Kurang!'
                                  : AppFormatters.formatRupiah(kembalian),
                              style: TextStyle(
                                color: kembalian < 0
                                    ? Colors.redAccent
                                    : Colors.yellowAccent,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        const Text(
                          'Pilih Rekening Tujuan Transfer',
                          style: TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        StreamBuilder<QuerySnapshot>(
                          stream: _firestore.collection('rekening').snapshots(),
                          builder: (context, snapshot) {
                            if (!snapshot.hasData) {
                              return const CircularProgressIndicator(
                                color: Colors.white,
                              );
                            }
                            List<DocumentSnapshot> validRekening = snapshot
                                .data!
                                .docs
                                .where((doc) {
                                  var dt = doc.data() as Map<String, dynamic>;
                                  String nama = (dt['nama'] ?? '')
                                      .toString()
                                      .toUpperCase();
                                  String kat = (dt['kategori'] ?? '')
                                      .toString()
                                      .toUpperCase();
                                  return nama != 'LACI' &&
                                      nama != 'CASHIER' &&
                                      kat != 'M-KIOS';
                                })
                                .toList();

                            if (selectedRekeningId == null ||
                                !validRekening.any(
                                  (d) => d.id == selectedRekeningId,
                                )) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted && validRekening.isNotEmpty) {
                                  setStatePayment(() {
                                    selectedRekeningId = validRekening.first.id;
                                    selectedRekeningNama =
                                        (validRekening.first.data()
                                            as Map<String, dynamic>)['nama'] ??
                                        '';
                                  });
                                }
                              });
                            }

                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value:
                                      validRekening.any(
                                        (d) => d.id == selectedRekeningId,
                                      )
                                      ? selectedRekeningId
                                      : null,
                                  isExpanded: true,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                  items: validRekening.map((doc) {
                                    var data =
                                        doc.data() as Map<String, dynamic>;
                                    String nama = data['nama'] ?? '';
                                    String an = data['a.n'] ?? '';
                                    String logoDb = (data['logo'] ?? '')
                                        .toString();
                                    String logoPath = logoDb.isNotEmpty
                                        ? logoDb
                                        : '${nama.toLowerCase().replaceAll(" ", "")}_round.png';
                                    if (!logoPath.endsWith('.png') &&
                                        !logoPath.endsWith('.jpg')) {
                                      logoPath += '.png';
                                    }

                                    return DropdownMenuItem(
                                      value: doc.id,
                                      child: Row(
                                        children: [
                                          Image.asset(
                                            'assets/logos/$logoPath',
                                            width: 24,
                                            height: 24,
                                            errorBuilder: (c, e, s) =>
                                                const Icon(
                                                  Icons.account_balance,
                                                  color: Colors.grey,
                                                ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              an.isNotEmpty
                                                  ? '$nama ($an)'
                                                  : nama,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    setStatePayment(() {
                                      selectedRekeningId = val!;
                                      selectedRekeningNama =
                                          (validRekening
                                                  .firstWhere(
                                                    (d) => d.id == val,
                                                  )
                                                  .data()
                                              as Map)['nama'] ??
                                          '';
                                    });
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                      ],

                      const SizedBox(height: 35),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.white),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              onPressed: () => Navigator.pop(sheetCtx),
                              child: const Text(
                                'BATAL',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.success,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              onPressed: () {
                                if (paymentMethod == 'CASH' && kembalian < 0) {
                                  NotificationHelper.showToast(context, 'Uang pelanggan kurang!', isError: true);
                                  return;
                                }
                                if (paymentMethod == 'TRANSFER' &&
                                    selectedRekeningId == null) {
                                  NotificationHelper.showToast(context, 'Pilih rekening tujuan!', isError: true);
                                  return;
                                }
                                Navigator.pop(sheetCtx);
                                _prosesCheckout(
                                  paymentMethod,
                                  uangPelanggan,
                                  kembalian,
                                  selectedRekeningId,
                                  selectedRekeningNama,
                                );
                              },
                              child: const Text(
                                'BAYAR SEKARANG',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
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

  Future<void> _prosesCheckout(
    String paymentMethod,
    int uangPelanggan,
    int kembalian,
    String? rekeningId,
    String rekeningNama,
  ) async {
    _showLoadingDialog('Memproses transaksi...');

    try {
      int totalJual = _totalPrice;
      int totalModal = _totalModal;
      int totalProfit = totalJual - totalModal;

      WriteBatch batch = _firestore.batch();
      String detailBarang = '';
      for (var item in _cart) {
        DocumentReference docRef = _firestore
            .collection('produk')
            .doc(item['id']);
        batch.update(docRef, {'stok': FieldValue.increment(-item['qty'])});

        String namaB = item['kategori'] == 'Voucher'
            ? '${item['nama']} ${item['provider']} ${item['kuota']}'
            : item['nama'];
        detailBarang += '${item['qty']}x $namaB, ';
      }
      detailBarang = detailBarang.substring(0, detailBarang.length - 2);

      if (paymentMethod == 'CASH') {
        detailBarang +=
            '\n(Tunai: ${AppFormatters.formatRupiahSingkat(uangPelanggan)} | Kembali: ${AppFormatters.formatRupiahSingkat(kembalian)})';
      }

      await batch.commit();

      String rekeningUtamaTarget = paymentMethod == 'CASH'
          ? 'LACI'
          : rekeningId!;

      final result = await _dbService.eksekusiTransaksiUtama(
        saldoChanges: {rekeningUtamaTarget: totalJual},
        rekeningUtama: rekeningUtamaTarget,
        dataHistori: {
          'jenis': 'Penjualan Produk',
          'rekening_sumber': paymentMethod == 'CASH' ? 'LACI' : rekeningNama,
          'nominal': totalModal,
          'biaya_admin': totalProfit,
          'kategori_tujuan': 'PRODUK / VOUCHER',
          'detail_tujuan': detailBarang,
        },
      );

      if (!mounted) return;
      Navigator.pop(context);

      showReceiptPopup(
        context,
        totalJual,
        paymentMethod == 'CASH' ? 'CASH' : rekeningNama,
        detailBarang,
        jenisTransaksi: 'Penjualan Produk',
        saldoCash: result['cashier_saldo'],
        idTransaksi: result['id_transaksi'],
      );

      setState(() => _cart.clear());
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      NotificationHelper.showToast(context, 'Transaksi gagal: $e', isError: true);
    }
  }

  // ===========================================================================
  // --- KOMPONEN UI ETALASE KIRI (PRODUK & PENCARIAN) ---
  // ===========================================================================
  Widget _buildProductSection(bool isDesktop) {
    return Column(
      children: [
        Container(
          color: AppColors.primary,
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_ios, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  Expanded(
                    child: _isSearching
                        ? SizedBox(
                            height: 40,
                            child: TextField(
                              controller: _searchCtrl,
                              focusNode: _searchFocusNode,
                              autofocus: true,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Cari Produk / Scan Barcode Fisik...',
                                filled: true,
                                fillColor: Colors.white,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                              // --- KUNCI SCANNER FISIK WINDOWS: Menangkap event tombol 'Enter' ---
                              onSubmitted: (value) {
                                if (value.isNotEmpty) {
                                  _prosesTambahProdukDariBarcode(value);
                                }
                              },
                              onChanged: (val) => setState(
                                () => _searchQuery = val.toLowerCase(),
                              ),
                            ),
                          )
                        : const Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'TRANSAKSI',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  letterSpacing: 1,
                                ),
                              ),
                              Text(
                                'KASIR / BELI',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                  ),
                  IconButton(
                    icon: Icon(
                      _isSearching ? Icons.close : Icons.search,
                      color: Colors.white,
                    ),
                    onPressed: () {
                      setState(() {
                        _isSearching = !_isSearching;
                        if (!_isSearching) {
                          _searchCtrl.clear();
                          _searchQuery = '';
                        } else {
                          FocusScope.of(context).requestFocus(_searchFocusNode);
                        }
                      });
                    },
                  ),

                  // --- KUNCI OS DETECTOR: Sembunyikan icon kamera jika di Windows ---
                  if (!Platform.isWindows)
                    IconButton(
                      icon: const Icon(
                        Icons.qr_code_scanner,
                        color: Colors.white,
                      ),
                      onPressed: _scanBarcode,
                    ),
                ],
              ),
              const SizedBox(height: 15),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _filterKategori,
                    isExpanded: true,
                    icon: const Icon(
                      Icons.arrow_drop_down,
                      color: Colors.white,
                    ),
                    dropdownColor: AppColors.primary,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                    items: ['Semua', 'Voucher', 'Barang']
                        .map(
                          (e) => DropdownMenuItem(
                            value: e,
                            child: Center(
                              child: Text(e == 'Semua' ? 'KATEGORI PRODUK' : e),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) => setState(() => _filterKategori = val!),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _firestore
                .collection('produk')
                .orderBy('waktu_update', descending: true)
                .snapshots(),
            builder: (streamCtx, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                );
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(
                  child: Text(
                    'Belum ada produk.',
                    style: TextStyle(color: Colors.grey),
                  ),
                );
              }

              var filteredDocs = snapshot.data!.docs.where((doc) {
                var data = doc.data() as Map<String, dynamic>;
                bool matchKategori =
                    _filterKategori == 'Semua' ||
                    data['kategori'] == _filterKategori;
                if (!matchKategori) return false;

                if (_searchQuery.isNotEmpty) {
                  String nama = (data['nama'] ?? '').toLowerCase();
                  String prov = (data['provider'] ?? '').toLowerCase();
                  String barcode = doc.id.toLowerCase();
                  if (!nama.contains(_searchQuery) &&
                      !prov.contains(_searchQuery) &&
                      !barcode.contains(_searchQuery)) {
                    return false;
                  }
                }
                return true;
              }).toList();

              if (filteredDocs.isEmpty) {
                return const Center(
                  child: Text(
                    'Pencarian tidak ditemukan.',
                    style: TextStyle(color: Colors.grey),
                  ),
                );
              }

              return GridView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: isDesktop ? 3 : 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.15,
                ),
                itemCount: filteredDocs.length,
                itemBuilder: (gridCtx, index) {
                  var doc = filteredDocs[index];
                  var data = doc.data() as Map<String, dynamic>;
                  bool isVoucher = data['kategori'] == 'Voucher';
                  String providerName = (data['provider'] ?? '').toString();
                  String logoImg = (data['logo'] ?? '').toString();
                  int hJual = data['harga_jual'] ?? data['harga'] ?? 0;
                  int stok = data['stok'] ?? 0;

                  int cartItemQty = 0;
                  try {
                    cartItemQty = _cart.firstWhere(
                      (item) => item['id'] == doc.id,
                    )['qty'];
                  } catch (e) {
                    cartItemQty = 0;
                  }

                  if (isVoucher && providerName.isNotEmpty) {
                    var matchProv = dbProviderList
                        .where(
                          (p) =>
                              (p['nama'] ?? '').toString().toUpperCase() ==
                              providerName.toUpperCase(),
                        )
                        .firstOrNull;
                    if (matchProv != null &&
                        (matchProv['logo'] ?? '').toString().isNotEmpty) {
                      logoImg = matchProv['logo'];
                    }
                  }

                  if (logoImg.isNotEmpty &&
                      !logoImg.endsWith('.png') &&
                      !logoImg.endsWith('.jpg')) {
                    logoImg += '.png';
                  }
                  if (logoImg.isEmpty) {
                    String targetName = isVoucher
                        ? providerName
                        : (data['nama'] ?? '');
                    if (targetName.isNotEmpty) {
                      logoImg =
                          '${targetName.toLowerCase().replaceAll(" ", "")}.png';
                    }
                  }

                  String namaProduk = data['nama'] ?? '';
                  String titleLine1 = isVoucher
                      ? '$namaProduk $providerName'.trim().toUpperCase()
                      : namaProduk.toUpperCase();
                  if (titleLine1.isEmpty) titleLine1 = 'BARANG';
                  String titleLine2 = isVoucher
                      ? (data['kuota'] ?? '').toString()
                      : '';

                  return GestureDetector(
                    onTap: () => _addToCart(doc),
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      color: cartItemQty > 0
                          ? Colors.green.shade50
                          : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                        side: BorderSide(
                          color: cartItemQty > 0
                              ? AppColors.success
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      elevation: 3,
                      child: Stack(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            titleLine1,
                                            style: const TextStyle(
                                              color: Colors.black,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          if (titleLine2.isNotEmpty)
                                            Text(
                                              titleLine2,
                                              style: const TextStyle(
                                                color: Colors.black54,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 11,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    CircleAvatar(
                                      radius: 20,
                                      backgroundColor: Colors.grey.shade200,
                                      child: logoImg.isNotEmpty
                                          ? Image.asset(
                                              'assets/logos/$logoImg',
                                              width: 28,
                                              height: 28,
                                              errorBuilder: (c, e, s) =>
                                                  const Icon(
                                                    Icons.image,
                                                    size: 20,
                                                    color: Colors.grey,
                                                  ),
                                            )
                                          : const Icon(
                                              Icons.inventory,
                                              size: 20,
                                              color: Colors.grey,
                                            ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Expanded(
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            Text(
                                              AppFormatters.formatRupiah(hJual),
                                              style: const TextStyle(
                                                color: AppColors.primary,
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Stok: $stok',
                                              style: TextStyle(
                                                color: stok > 0
                                                    ? Colors.black
                                                    : Colors.red,
                                                fontSize: 12,
                                                fontWeight: FontWeight.w900,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.end,
                                        children: [
                                          if (cartItemQty > 0)
                                            Container(
                                              padding: const EdgeInsets.all(6),
                                              decoration: const BoxDecoration(
                                                color: AppColors.success,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Text(
                                                cartItemQty.toString(),
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            )
                                          else
                                            const Icon(
                                              Icons.add_circle,
                                              color: AppColors.primary,
                                              size: 28,
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (stok <= 0)
                            Positioned.fill(
                              child: Container(
                                color: Colors.red.withValues(alpha: 0.55),
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'STOK HABIS',
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.w900,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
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
    );
  }

  // ===========================================================================
  // --- FUNGSI 3: KERANJANG KANAN (KHUSUS DESKTOP PC) ---
  // ===========================================================================
  Widget _buildCartPanelDesktop() {
    return Container(
      width: 380, // Lebar tetap untuk panel keranjang di layar PC
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(-5, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            color: AppColors.primary,
            child: const Row(
              children: [
                Icon(Icons.shopping_cart, color: Colors.white),
                SizedBox(width: 10),
                Text(
                  'Keranjang Belanja',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          if (_cart.isEmpty)
            const Expanded(
              child: Center(
                child: Text(
                  'Keranjang masih kosong',
                  style: TextStyle(color: Colors.grey, fontSize: 16),
                ),
              ),
            )
          else
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _cart.length,
                itemBuilder: (context, index) {
                  var item = _cart[index];
                  String detailNama = item['kategori'] == 'Voucher'
                      ? '${item['nama']} ${item['provider']} ${item['kuota']}'
                      : item['nama'];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                detailNama,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AppFormatters.formatRupiah(item['harga_jual']),
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.remove_circle_outline,
                                color: Colors.redAccent,
                              ),
                              onPressed: () => _updateQty(index, -1),
                            ),
                            Text(
                              item['qty'].toString(),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.add_circle_outline,
                                color: Colors.green,
                              ),
                              onPressed: () => _updateQty(index, 1),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          if (_cart.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border: Border(top: BorderSide(color: Colors.grey.shade300)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Pembayaran:',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                        ),
                      ),
                      Text(
                        AppFormatters.formatRupiah(_totalPrice),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.success,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      onPressed: _showPaymentDialog,
                      child: const Text(
                        'BAYAR SEKARANG',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // --- POPUP KERANJANG BAWAH (KHUSUS HP) ---
  void _showCartSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (context, setStateSheet) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              decoration: const BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: const BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(30),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Keranjang Belanja',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.pop(sheetContext),
                        ),
                      ],
                    ),
                  ),
                  if (_cart.isEmpty)
                    const Expanded(
                      child: Center(
                        child: Text(
                          'Keranjang masih kosong',
                          style: TextStyle(color: Colors.grey, fontSize: 16),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _cart.length,
                        itemBuilder: (context, index) {
                          var item = _cart[index];
                          String detailNama = item['kategori'] == 'Voucher'
                              ? '${item['nama']} ${item['provider']} ${item['kuota']}'
                              : item['nama'];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(15),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.05),
                                  blurRadius: 5,
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        detailNama,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        AppFormatters.formatRupiah(
                                          item['harga_jual'],
                                        ),
                                        style: const TextStyle(
                                          color: AppColors.primary,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: const Icon(
                                        Icons.remove_circle_outline,
                                        color: Colors.redAccent,
                                      ),
                                      onPressed: () {
                                        _updateQty(index, -1);
                                        setStateSheet(() {});
                                        if (_cart.isEmpty) {
                                          Navigator.pop(sheetContext);
                                        }
                                      },
                                    ),
                                    Text(
                                      item['qty'].toString(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.add_circle_outline,
                                        color: Colors.green,
                                      ),
                                      onPressed: () {
                                        _updateQty(index, 1);
                                        setStateSheet(() {});
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  if (_cart.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 10,
                            offset: const Offset(0, -5),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Total Pembayaran:',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.grey,
                                ),
                              ),
                              Text(
                                AppFormatters.formatRupiah(_totalPrice),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 15),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.success,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              onPressed: () {
                                Navigator.pop(sheetContext);
                                _showPaymentDialog();
                              },
                              child: const Text(
                                'BAYAR SEKARANG',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ===========================================================================
  // --- BUILDER UTAMA MENGGUNAKAN LAYOUT BUILDER (RESPONSIVE) ---
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Jika lebar layar lebih dari 800px, asumsikan ini adalah Desktop/Tablet Landscape
            bool isDesktop = constraints.maxWidth >= 800;

            if (isDesktop) {
              return Row(
                children: [
                  Expanded(
                    child: _buildProductSection(true), // Kiri: Etalase
                  ),
                  _buildCartPanelDesktop(), // Kanan: Keranjang Tetap
                ],
              );
            }

            // Jika HP (Layar sempit), kembalikan desain asli
            return _buildProductSection(false);
          },
        ),
      ),

      // Floating Cart Bottom Bar (HANYA MUNCUL DI HP)
      bottomNavigationBar: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 800) {
            return const SizedBox.shrink(); // Hilangkan bar bawah jika di PC
          }

          return _cart.isNotEmpty
              ? GestureDetector(
                  onTap: _showCartSheet,
                  child: Container(
                    margin: const EdgeInsets.all(16),
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.4),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: 20),
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            const Icon(
                              Icons.shopping_cart,
                              color: Colors.white,
                              size: 28,
                            ),
                            Positioned(
                              right: -5,
                              top: -5,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  _totalItems.toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 15),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Total Belanja',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
                              ),
                              Text(
                                AppFormatters.formatRupiah(_totalPrice),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 10,
                          ),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.only(
                              topRight: Radius.circular(30),
                              bottomRight: Radius.circular(30),
                            ),
                          ),
                          child: const Row(
                            children: [
                              Text(
                                'Lihat',
                                style: TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right,
                                color: AppColors.primary,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : const SizedBox();
        },
      ),
    );
  }
}

