import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../core/responsive_helper.dart';
import '../core/notification_helper.dart';
import '../widgets/custom_label.dart';
import '../widgets/custom_pill_toggle.dart';
import '../widgets/row_detail.dart';
import '../services/network_service.dart';
import '../services/database_service.dart';

class PulsaPaketPage extends StatefulWidget {
  const PulsaPaketPage({super.key});

  @override
  State<PulsaPaketPage> createState() => _PulsaPaketPageState();
}

class _PulsaPaketPageState extends State<PulsaPaketPage> {
  final _formKey = GlobalKey<FormState>();
  final DatabaseService _dbService = DatabaseService();

  final nomorHpController = TextEditingController();
  final keteranganPaketController = TextEditingController();
  final nominalPaketController = TextEditingController();

  String jenisTransaksi = 'Pulsa';

  // MENGGUNAKAN DOC ID UNTUK MEMBEDAKAN REKENING YANG NAMANYA SAMA
  String? selectedRekeningSumberId;
  String selectedRekeningSumberNama = '';

  int selectedNominal = 0;
  int adminFee = 0;
  bool _isOverLimit = false;

  // --- STATE PROVIDER DINAMIS ---
  List<Map<String, dynamic>> dbProviderList = [];
  StreamSubscription<QuerySnapshot>? _providerSub;
  String detectedProviderNama = '';
  String detectedProviderLogo = '';

  bool _isConnected = true;
  late StreamSubscription _connectivitySubscription;

  final List<int> nominalList = [
    5000,
    10000,
    15000,
    20000,
    25000,
    30000,
    35000,
    40000,
    45000,
    50000,
    55000,
    60000,
    65000,
    70000,
    75000,
    80000,
    85000,
    90000,
    95000,
    100000,
    150000,
    200000,
    300000,
    500000,
    1000000,
  ];

  @override
  void initState() {
    super.initState();
    nominalPaketController.addListener(_hitungAdminDariManual);
    nomorHpController.addListener(_deteksiProvider);
    _initConnectivity();
    _listenProvider(); // Memanggil data provider dari database
  }

  @override
  void dispose() {
    _connectivitySubscription.cancel();
    _providerSub?.cancel();
    nomorHpController.removeListener(_deteksiProvider);
    nominalPaketController.removeListener(_hitungAdminDariManual);
    nomorHpController.dispose();
    keteranganPaketController.dispose();
    nominalPaketController.dispose();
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

  // --- FUNGSI MENGAMBIL DATA PROVIDER DARI DATABASE ---
  void _listenProvider() {
    _providerSub = FirebaseFirestore.instance
        .collection('provider')
        .snapshots()
        .listen((snapshot) {
          List<Map<String, dynamic>> temp = [];
          for (var doc in snapshot.docs) {
            temp.add(doc.data());
          }
          if (mounted) {
            setState(() {
              dbProviderList = temp;
              _deteksiProvider(); // Panggil ulang deteksi jika data berubah
            });
          }
        });
  }

  // --- FUNGSI DETEKSI PROVIDER DINAMIS (ANTI ERROR) ---
  void _deteksiProvider() {
    String number = nomorHpController.text.replaceAll(RegExp(r'[^0-9]'), '');
    String tempProviderNama = '';
    String tempProviderLogo = '';

    if (number.length >= 4) {
      for (var provider in dbProviderList) {
        var jenisNomor = provider['jenis_nomor'];
        List<String> prefixes = [];

        // KODE AMAN: Membaca segala bentuk inputan database (Array, String, maupun Angka)
        if (jenisNomor is List) {
          prefixes = jenisNomor.map((e) => e.toString().trim()).toList();
        } else if (jenisNomor is String) {
          prefixes = jenisNomor.split(',').map((e) => e.trim()).toList();
        } else if (jenisNomor != null) {
          prefixes = [jenisNomor.toString().trim()];
        }

        // Cek apakah nomor cocok dengan prefix di database
        bool isMatch = false;
        for (String prefix in prefixes) {
          if (prefix.isNotEmpty && number.startsWith(prefix)) {
            isMatch = true;
            break;
          }
        }

        if (isMatch) {
          tempProviderNama = provider['nama']?.toString() ?? '';
          tempProviderLogo = provider['logo']?.toString() ?? '';
          break; // Berhenti mengecek karena provider sudah ketemu
        }
      }
    }

    // Hanya update UI jika ada perubahan provider yang terdeteksi
    if (detectedProviderNama != tempProviderNama) {
      setState(() {
        detectedProviderNama = tempProviderNama;
        detectedProviderLogo = tempProviderLogo;

        // Kosongkan ID agar StreamBuilder OTOMATIS mencari rekening target
        // berdasarkan kecocokan field 'provider' yang baru
        selectedRekeningSumberId = null;
      });
    }
  }

  void _hitungAdminDariManual() {
    if (jenisTransaksi != 'Paket Data') return;
    String cleanText = nominalPaketController.text.replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );
    if (cleanText.isEmpty) {
      setState(() {
        selectedNominal = 0;
        _hitungAdminLogic();
      });
      return;
    }
    setState(() {
      selectedNominal = int.parse(cleanText);
      _hitungAdminLogic();
    });
  }

  void _hitungAdminLogic() {
    if (selectedNominal == 0) {
      adminFee = 0;
      _isOverLimit = false;
      return;
    }
    if (selectedNominal <= 99000) {
      adminFee = 2000;
      _isOverLimit = false;
    } else if (selectedNominal <= 499000) {
      adminFee = 3000;
      _isOverLimit = false;
    } else if (selectedNominal <= 1000000) {
      adminFee = 5000;
      _isOverLimit = false;
    } else {
      adminFee = 0;
      _isOverLimit = true;
    }
  }

  void _showKonfirmasiDialog() {
    if (!_formKey.currentState!.validate()) return;
    if (selectedNominal == 0) {
      NotificationHelper.showToast(
        context,
        'Pilih atau isi nominal terlebih dahulu!',
        isError: true,
      );
      return;
    }
    if (selectedRekeningSumberId == null) {
      NotificationHelper.showToast(
        context,
        'Pilih rekening pemotong saldo terlebih dahulu!',
        isError: true,
      );
      return;
    }

    int totalCash = selectedNominal + adminFee;
    String detailTujuan = nomorHpController.text.trim();
    if (jenisTransaksi == 'Paket Data' &&
        keteranganPaketController.text.isNotEmpty) {
      detailTujuan += ' (${keteranganPaketController.text.trim()})';
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.phone_android, color: AppColors.primary),
              SizedBox(width: 10),
              Text(
                'Konfirmasi',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
          // --- KUNCI RESPONSIVE POPUP: Batasi lebar & cegah overflow landscape ---
          content: SizedBox(
            width: 400,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pastikan nomor HP sudah benar sebelum pulsa/paket dikirim.',
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      children: [
                        RowDetail(label: 'Jenis', value: jenisTransaksi),
                        RowDetail(label: 'Nomor HP', value: detailTujuan),
                        if (detectedProviderNama.isNotEmpty)
                          RowDetail(
                            label: 'Provider',
                            value: detectedProviderNama.toUpperCase(),
                            isBold: true,
                          ),
                        const Divider(),
                        RowDetail(
                          label: 'Harga Modal',
                          value: AppFormatters.formatRupiah(selectedNominal),
                        ),
                        RowDetail(
                          label: 'Biaya Admin',
                          value: AppFormatters.formatRupiah(adminFee),
                        ),
                        const Divider(color: Colors.grey),
                        RowDetail(
                          label: 'Tagih Cash',
                          value: AppFormatters.formatRupiah(totalCash),
                          isBold: true,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Saldo $selectedRekeningSumberNama dipotong ${AppFormatters.formatRupiah(selectedNominal)}.',
                          style: const TextStyle(
                            color: Colors.red,
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text(
                'Batal',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () {
                Navigator.pop(dialogContext);
                _eksekusiDatabase(detailTujuan, totalCash);
              },
              child: const Text(
                'PROSES',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _eksekusiDatabase(String detailTujuan, int totalCash) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) =>
          const Center(child: CircularProgressIndicator(color: Colors.white)),
    );

    try {
      final result = await _dbService.eksekusiTransaksiUtama(
        saldoChanges: {
          selectedRekeningSumberId!: -selectedNominal,
          'LACI': totalCash,
        },
        rekeningUtama: selectedRekeningSumberId!,
        dataHistori: {
          'jenis': 'Pembayaran $jenisTransaksi',
          'provider': detectedProviderNama.isNotEmpty
              ? detectedProviderNama
              : '-',
          'rekening_sumber': selectedRekeningSumberNama,
          'nominal': selectedNominal,
          'biaya_admin': adminFee,
          'kategori_tujuan': jenisTransaksi,
          'detail_tujuan': detailTujuan,
        },
      );

      if (!mounted) return;
      Navigator.pop(context);

      Navigator.pop(context, {
        'status': 'success',
        'jenis': 'Pembayaran $jenisTransaksi',
        'provider': detectedProviderNama.isNotEmpty
            ? detectedProviderNama
            : '-',
        'amount': selectedNominal,
        'account': selectedRekeningSumberNama,
        'detail_transaksi': detailTujuan,
        'sisa_saldo': result['sisa_saldo'],
        'cashier_saldo': result['cashier_saldo'],
        'id_transaksi': result['id_transaksi'],
      });
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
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
                width: ResponsiveHelper.getMaxContentWidth(
                  constraints.maxWidth,
                ),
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
                                    'PULSA / PAKET',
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
                            text: 'Nomor HP Tujuan',
                            isBold: true,
                          ),
                          TextFormField(
                            controller: nomorHpController,
                            keyboardType: TextInputType.phone,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                              letterSpacing: 1.5,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: InputDecoration(
                              hintText: '0812...',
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
                              // --- MENGAMBIL LOGO DARI DATABASE PROVIDER DENGAN PENCEGAHAN ERROR ---
                              suffixIcon: detectedProviderNama.isNotEmpty
                                  ? Padding(
                                      padding: const EdgeInsets.only(right: 15),
                                      child: Builder(
                                        builder: (context) {
                                          String logoStr =
                                              detectedProviderLogo.isNotEmpty
                                              ? detectedProviderLogo
                                              : '${detectedProviderNama.toLowerCase().replaceAll(" ", "")}.png';

                                          if (!logoStr.endsWith('.png') &&
                                              !logoStr.endsWith('.jpg')) {
                                            logoStr += '.png';
                                          }

                                          return Image.asset(
                                            'assets/logos/$logoStr',
                                            width: 40,
                                            height: 40,
                                            fit: BoxFit.contain,
                                            errorBuilder:
                                                (context, error, stackTrace) =>
                                                    const Icon(
                                                      Icons.sim_card,
                                                      color: Colors.grey,
                                                    ),
                                          );
                                        },
                                      ),
                                    )
                                  : const Icon(
                                      Icons.contact_phone,
                                      color: Colors.grey,
                                    ),
                            ),
                            validator: (value) =>
                                (value == null || value.isEmpty)
                                ? 'Wajib diisi'
                                : (value.length < 10
                                      ? 'Nomor terlalu pendek'
                                      : null),
                          ),
                          const SizedBox(height: 25),

                          const CustomLabel(
                            text: 'Pilih Jenis Layanan',
                            isBold: true,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              CustomPillToggle(
                                title: "PULSA",
                                isSelected: jenisTransaksi == 'Pulsa',
                                onTap: () {
                                  setState(() {
                                    jenisTransaksi = 'Pulsa';
                                    selectedNominal = 0;
                                    _hitungAdminLogic();
                                  });
                                },
                              ),
                              const SizedBox(width: 12),
                              CustomPillToggle(
                                title: "PAKET DATA",
                                isSelected: jenisTransaksi == 'Paket Data',
                                onTap: () {
                                  setState(() {
                                    jenisTransaksi = 'Paket Data';
                                    selectedNominal = 0;
                                    nominalPaketController.clear();
                                    _hitungAdminLogic();
                                  });
                                },
                              ),
                            ],
                          ),

                          if (jenisTransaksi == 'Paket Data') ...[
                            const SizedBox(height: 15),
                            const CustomLabel(
                              text: 'Keterangan Paket (Opsional)',
                            ),
                            TextFormField(
                              controller: keteranganPaketController,
                              textCapitalization: TextCapitalization.words,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              decoration: InputDecoration(
                                hintText: 'Contoh: Combo Sakti 15GB',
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
                            ),
                          ],

                          const SizedBox(height: 35),

                          if (jenisTransaksi == 'Pulsa') ...[
                            const CustomLabel(
                              text: 'Pilih Nominal Pulsa',
                              isBold: true,
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: nominalList.map((nominal) {
                                bool isSelected = selectedNominal == nominal;
                                return ChoiceChip(
                                  label: Text(
                                    AppFormatters.formatRupiahSingkat(nominal),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.black87,
                                    ),
                                  ),
                                  selected: isSelected,
                                  selectedColor: AppColors.primary,
                                  backgroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(15),
                                  ),
                                  onSelected: (selected) {
                                    if (selected) {
                                      setState(() {
                                        selectedNominal = nominal;
                                        _hitungAdminLogic();
                                      });
                                    }
                                  },
                                );
                              }).toList(),
                            ),
                          ] else ...[
                            const CustomLabel(
                              text: 'Ketik Harga Modal Paket (Rp)',
                              isBold: true,
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: nominalPaketController,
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
                                  (jenisTransaksi == 'Paket Data' &&
                                      (value == null || value.isEmpty))
                                  ? 'Wajib diisi'
                                  : null,
                            ),
                          ],

                          if (_isOverLimit)
                            const Padding(
                              padding: EdgeInsets.only(top: 8, left: 10),
                              child: Text(
                                'âŒ Transaksi tidak melayani di atas Rp 1.000.000!',
                                style: TextStyle(
                                  color: AppColors.warning,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),

                          const SizedBox(height: 35),

                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white30),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Harga Modal',
                                      style: TextStyle(color: Colors.white70),
                                    ),
                                    Text(
                                      AppFormatters.formatRupiah(
                                        selectedNominal,
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'Admin / Keuntungan',
                                      style: TextStyle(color: Colors.white70),
                                    ),
                                    Text(
                                      AppFormatters.formatRupiah(adminFee),
                                      style: const TextStyle(
                                        color: Colors.yellowAccent,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 8),
                                  child: Divider(color: Colors.white30),
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    const Text(
                                      'TOTAL DITAGIH KE PELANGGAN',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      AppFormatters.formatRupiah(
                                        selectedNominal + adminFee,
                                      ),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 35),

                          const CustomLabel(
                            text: 'Bayar Modal Menggunakan Rekening',
                          ),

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
                                String kategori = data['kategori'] ?? '';

                                bool isTarget = false;
                                if (kategori == 'M-KIOS') {
                                  isTarget = true;
                                } else if (kategori.isEmpty) {
                                  String upperNama = nama.toUpperCase();
                                  if (upperNama == 'BUKU AGENT' ||
                                      upperNama == 'IM3KIOS' ||
                                      upperNama == 'M-KIOS' ||
                                      upperNama == 'DIGIPOS') {
                                    isTarget = true;
                                  }
                                }

                                if (isTarget) {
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
                                    'Belum ada rekening M-KIOS.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey,
                                    ),
                                  ),
                                );
                              }

                              // --- LOGIKA SMART AUTO-SELECT REKENING ---
                              if (selectedRekeningSumberId == null ||
                                  !validRekeningDocs.any(
                                    (d) => d.id == selectedRekeningSumberId,
                                  )) {
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  if (mounted && validRekeningDocs.isNotEmpty) {
                                    setState(() {
                                      // 1. Cari rekening yang field 'provider'-nya SAMA dengan provider yang dideteksi
                                      var match = validRekeningDocs.where((d) {
                                        String providerRekening =
                                            ((d.data()
                                                        as Map<
                                                          String,
                                                          dynamic
                                                        >)['provider'] ??
                                                    '')
                                                .toString()
                                                .toUpperCase();
                                        return providerRekening ==
                                                detectedProviderNama
                                                    .toUpperCase() &&
                                            detectedProviderNama.isNotEmpty;
                                      }).firstOrNull;

                                      // 2. Jika tidak ketemu (atau field provider kosong), cari default fallback
                                      match ??= validRekeningDocs.where((d) {
                                        String n =
                                            ((d.data()
                                                        as Map<
                                                          String,
                                                          dynamic
                                                        >)['nama'] ??
                                                    '')
                                                .toString()
                                                .toUpperCase();
                                        return n == 'BUKU AGENT' ||
                                            n == 'DIGIPOS';
                                      }).firstOrNull;

                                      // 3. Jika tetap tidak ada, ambil urutan pertama saja
                                      match ??= validRekeningDocs.first;

                                      selectedRekeningSumberId = match.id;
                                      selectedRekeningSumberNama =
                                          (match.data()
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
                                backgroundColor: (!_isConnected || _isOverLimit)
                                    ? Colors.grey.shade400
                                    : AppColors.button,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                elevation: (!_isConnected || _isOverLimit)
                                    ? 0
                                    : 5,
                              ),
                              onPressed: (!_isConnected || _isOverLimit)
                                  ? null
                                  : _showKonfirmasiDialog,
                              child: Text(
                                !_isConnected
                                    ? 'MENUNGGU INTERNET...'
                                    : 'KIRIM PULSA / PAKET',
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
