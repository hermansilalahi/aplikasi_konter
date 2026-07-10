import 'dart:async';
import 'package:flutter/material.dart';
import '../core/notification_helper.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../widgets/custom_label.dart';
import '../services/network_service.dart';
import '../services/database_service.dart';

class PembayaranPage extends StatefulWidget {
  const PembayaranPage({super.key});

  @override
  State<PembayaranPage> createState() => _PembayaranPageState();
}

class _PembayaranPageState extends State<PembayaranPage> {
  final _formKey = GlobalKey<FormState>();
  final DatabaseService _dbService = DatabaseService();

  final amountController = TextEditingController();
  final adminController = TextEditingController(text: '2000');
  final nomorPelangganController = TextEditingController();
  final namaPelangganController = TextEditingController();

  String selectedKategori = 'Token Listrik';

  // MENGGUNAKAN DOC ID UNTUK MEMBEDAKAN REKENING YANG NAMANYA SAMA
  String? selectedRekeningSumberId;
  String selectedRekeningSumberNama = '';

  bool _isConnected = true;
  late StreamSubscription _connectivitySubscription;

  final List<String> kategoriList = [
    'Token Listrik',
    'Tagihan PLN',
    'PDAM',
    'Indihome / Wifi',
    'BPJS',
    'Tiket Pesawat',
    'Tiket Kereta Api',
    'Topup e-Toll',
    'QRIS',
    'Lainnya',
  ];

  @override
  void initState() {
    super.initState();
    _initConnectivity();
  }

  @override
  void dispose() {
    _connectivitySubscription.cancel();
    amountController.dispose();
    adminController.dispose();
    nomorPelangganController.dispose();
    namaPelangganController.dispose();
    super.dispose();
  }

  Future<void> _initConnectivity() async {
    bool isConnected = await NetworkService.isConnected();
    if (mounted) {
      setState(() => _isConnected = isConnected);
    }

    _connectivitySubscription = NetworkService.connectivityStream.listen((
      status,
    ) {
      if (mounted) {
        setState(() => _isConnected = status);
      }
    });
  }

  void _showKonfirmasiDialog() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (selectedRekeningSumberId == null) {
      NotificationHelper.showToast(context, 'Pilih rekening pemotong saldo terlebih dahulu!', isError: true);
      return;
    }

    final int amount = int.tryParse(amountController.text.replaceAll('.', '')) ?? 0;
    final int adminFee = int.tryParse(adminController.text.replaceAll('.', '')) ?? 0;
    final int totalCash = amount + adminFee;
    final String detailTujuan = '${nomorPelangganController.text} - ${namaPelangganController.text}';

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        title: const Text('Konfirmasi Pembayaran', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Jenis: Pembayaran $selectedKategori', style: const TextStyle(color: Colors.white70)),
            Text('Tujuan: $detailTujuan', style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 8),
            Text('Nominal: ${AppFormatters.formatRupiah(amount)}', style: const TextStyle(color: Colors.white)),
            Text('Biaya Admin: ${AppFormatters.formatRupiah(adminFee)}', style: const TextStyle(color: Colors.white)),
            const Divider(color: Colors.white24),
            Text('Total Bayar: ${AppFormatters.formatRupiah(totalCash)}', style: const TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold)),
            Text('Pemotong Saldo: $selectedRekeningSumberNama', style: const TextStyle(color: Colors.orangeAccent)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
            onPressed: () async {
              Navigator.pop(context); // Tutup dialog
              _prosesTransaksi(amount, adminFee, totalCash, detailTujuan);
            },
            child: const Text('BAYAR SEKARANG', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _prosesTransaksi(int amount, int adminFee, int totalCash, String detailTujuan) async {
    try {
      final result = await _dbService.eksekusiTransaksiUtama(
        saldoChanges: {selectedRekeningSumberId!: -amount, 'LACI': totalCash},
        rekeningUtama: selectedRekeningSumberId!,
        dataHistori: {
          'jenis': 'Pembayaran $selectedKategori',
          'rekening_sumber': selectedRekeningSumberNama,
          'nominal': amount,
          'biaya_admin': adminFee,
          'kategori_tujuan': selectedKategori,
          'detail_tujuan': detailTujuan,
        },
      );

      if (!mounted) return;

      Navigator.pop(context, {
        'status': 'success',
        'jenis': 'Pembayaran $selectedKategori',
        'amount': amount,
        'account': selectedRekeningSumberNama,
        'detail_transaksi': detailTujuan,
        'sisa_saldo': result['sisa_saldo'],
        'cashier_saldo': result['cashier_saldo'],
        'id_transaksi': result['id_transaksi'],
      });
    } catch (e) {
      if (!mounted) return;
      NotificationHelper.showToast(context, 'Error: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        // --- KUNCI RESPONSIVITAS LAYAR FORM: Menggunakan LayoutBuilder ---
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: Container(
                // Kunci batas maksimal lebar agar tidak melar di PC
                width: constraints.maxWidth > 600 ? 600 : double.infinity,
                height: double.infinity,
                color: AppColors.primary,
                padding: const EdgeInsets.all(16),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(30),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 30,
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: IconButton(
                                  icon: const Icon(
                                    Icons.arrow_back_ios,
                                    color: Colors.white,
                                  ),
                                  onPressed: () => Navigator.pop(context),
                                ),
                              ),
                              const Column(
                                children: [
                                  Text(
                                    'TRANSAKSI',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  Text(
                                    'PEMBAYARAN',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 30),

                          if (!_isConnected)
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(bottom: 20),
                              padding: const EdgeInsets.symmetric(
                                vertical: 12,
                                horizontal: 16,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.error,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: const Row(
                                children: [
                                  Icon(
                                    Icons.wifi_off,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Tidak ada internet! Transaksi dihentikan sementara.',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          const CustomLabel(
                            text: 'Pilih Jenis Layanan / Tagihan',
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: selectedKategori,
                                isExpanded: true,
                                icon: const Icon(
                                  Icons.arrow_drop_down,
                                  color: Colors.black,
                                  size: 30,
                                ),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                                items: kategoriList
                                    .map(
                                      (e) => DropdownMenuItem(
                                        value: e,
                                        child: Text(e),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => selectedKategori = val);
                                  }
                                },
                              ),
                            ),
                          ),

                          const SizedBox(height: 25),

                          const CustomLabel(text: 'Nomor Pelanggan / Tagihan'),
                          TextFormField(
                            controller: nomorPelangganController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(30),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            validator: (value) =>
                                (value == null || value.isEmpty)
                                ? 'Wajib diisi'
                                : null,
                          ),

                          const SizedBox(height: 20),
                          const CustomLabel(text: 'Atas Nama'),
                          TextFormField(
                            controller: namaPelangganController,
                            textCapitalization: TextCapitalization.words,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(30),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            validator: (value) =>
                                (value == null || value.isEmpty)
                                ? 'Wajib diisi'
                                : null,
                          ),

                          const SizedBox(height: 35),

                          const CustomLabel(text: 'Nominal Tagihan Asli (Rp)'),
                          TextFormField(
                            controller: amountController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              CurrencyInputFormatter(),
                            ],
                            decoration: InputDecoration(
                              prefixText: 'Rp. ',
                              prefixStyle: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(30),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            validator: (value) =>
                                (value == null || value.isEmpty)
                                ? 'Wajib diisi'
                                : null,
                          ),

                          const SizedBox(height: 20),

                          const CustomLabel(
                            text: 'Biaya Jasa / Admin (Uang Tunai ke Laci)',
                          ),
                          TextFormField(
                            controller: adminController,
                            keyboardType: TextInputType.number,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              CurrencyInputFormatter(),
                            ],
                            decoration: InputDecoration(
                              prefixText: 'Rp. ',
                              prefixStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                              filled: true,
                              fillColor: Colors.white,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(30),
                                borderSide: BorderSide.none,
                              ),
                            ),
                            validator: (value) =>
                                (value == null || value.isEmpty)
                                ? 'Wajib diisi (isi 0)'
                                : null,
                          ),

                          const SizedBox(height: 35),

                          const CustomLabel(
                            text: 'Bayar Tagihan Menggunakan Saldo',
                          ),

                          // --- STREAMBUILDER DENGAN PENDETEKSI DOC ID, NAMA A.N & LOGO DINAMIS ---
                          StreamBuilder<QuerySnapshot>(
                            stream: FirebaseFirestore.instance
                                .collection('rekening')
                                .snapshots(),
                            builder: (context, snapshot) {
                              if (!snapshot.hasData) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 15,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  child: const Text(
                                    'Memuat data...',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey,
                                    ),
                                  ),
                                );
                              }

                              List<DocumentSnapshot> validRekeningDocs = [];

                              for (var doc in snapshot.data!.docs) {
                                var data = doc.data() as Map<String, dynamic>;
                                String nama = data['nama'] ?? doc.id;

                                if (nama.toUpperCase() != 'LACI' &&
                                    nama.toUpperCase() != 'CASHIER') {
                                  validRekeningDocs.add(doc);
                                }
                              }

                              if (validRekeningDocs.isEmpty) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 15,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  child: const Text(
                                    'Belum ada rekening terdaftar.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey,
                                    ),
                                  ),
                                );
                              }

                              if (selectedRekeningSumberId == null ||
                                  !validRekeningDocs.any(
                                    (d) => d.id == selectedRekeningSumberId,
                                  )) {
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  if (mounted && validRekeningDocs.isNotEmpty) {
                                    setState(() {
                                      // MENCARI BUKU AGENT SEBAGAI DEFAULT
                                      int targetIndex = validRekeningDocs
                                          .indexWhere((doc) {
                                            String nama =
                                                ((doc.data()
                                                            as Map<
                                                              String,
                                                              dynamic
                                                            >)['nama'] ??
                                                        '')
                                                    .toString()
                                                    .toUpperCase();
                                            return nama == 'BUKU AGENT';
                                          });

                                      var targetDoc = targetIndex != -1
                                          ? validRekeningDocs[targetIndex]
                                          : validRekeningDocs.first;

                                      selectedRekeningSumberId = targetDoc.id;
                                      selectedRekeningSumberNama =
                                          (targetDoc.data()
                                              as Map<
                                                String,
                                                dynamic
                                              >)['nama'] ??
                                          '';
                                    });
                                  }
                                });
                              }

                              return Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value:
                                        validRekeningDocs.any(
                                          (d) =>
                                              d.id == selectedRekeningSumberId,
                                        )
                                        ? selectedRekeningSumberId
                                        : null,
                                    isExpanded: true,
                                    icon: const Icon(
                                      Icons.arrow_drop_down,
                                      color: Colors.black,
                                      size: 30,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black,
                                    ),
                                    items: validRekeningDocs.map((doc) {
                                      var data =
                                          doc.data() as Map<String, dynamic>;
                                      String nama = data['nama'] ?? '';
                                      String an = data['a.n'] ?? '';

                                      String labelRekening = an.isNotEmpty
                                          ? '$nama ($an)'
                                          : nama;

                                      // --- LOGO DIAMBIL DARI DATABASE (FALLBACK KE NAMA) ---
                                      String logoDb = (data['logo'] ?? '')
                                          .toString();
                                      String logoPath =
                                          'assets/logos/${logoDb.isNotEmpty ? logoDb : '${nama.toLowerCase().replaceAll(" ", "")}_round.png'}';

                                      return DropdownMenuItem(
                                        value: doc.id,
                                        child: Row(
                                          children: [
                                            Image.asset(
                                              logoPath,
                                              width: 32,
                                              height: 32,
                                              errorBuilder: (ctx, err, stack) =>
                                                  const Icon(
                                                    Icons
                                                        .account_balance_wallet,
                                                    color: Colors.grey,
                                                  ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                labelRekening,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      setState(() {
                                        selectedRekeningSumberId = val!;
                                        var selectedDoc = validRekeningDocs
                                            .firstWhere((d) => d.id == val);
                                        selectedRekeningSumberNama =
                                            (selectedDoc.data()
                                                as Map<
                                                  String,
                                                  dynamic
                                                >)['nama'] ??
                                            '';
                                      });
                                    },
                                  ),
                                ),
                              );
                            },
                          ),

                          const SizedBox(height: 50),

                          SizedBox(
                            width: double.infinity,
                            height: 55,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: !_isConnected
                                    ? Colors.grey.shade400
                                    : AppColors.button,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                elevation: !_isConnected ? 0 : 5,
                              ),
                              onPressed: !_isConnected
                                  ? null
                                  : _showKonfirmasiDialog,
                              child: Text(
                                !_isConnected
                                    ? 'MENUNGGU INTERNET...'
                                    : 'PROSES TRANSAKSI',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}




