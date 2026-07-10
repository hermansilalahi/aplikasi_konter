import 'dart:async';
import 'package:flutter/material.dart';
import '../core/notification_helper.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../widgets/custom_label.dart';
import '../widgets/custom_pill_toggle.dart';
import '../services/network_service.dart';
import '../services/database_service.dart';

class TarikTunaiPage extends StatefulWidget {
  const TarikTunaiPage({super.key});

  @override
  State<TarikTunaiPage> createState() => _TarikTunaiPageState();
}

class _TarikTunaiPageState extends State<TarikTunaiPage> {
  final _formKey = GlobalKey<FormState>();
  final DatabaseService _dbService = DatabaseService();

  final amountController = TextEditingController();
  final adminController = TextEditingController(text: '0');
  final bankOwnerController = TextEditingController();
  final ewalletPhoneController = TextEditingController();
  final manualBankController = TextEditingController();
  final manualEwalletController = TextEditingController();

  // MENGGUNAKAN DOC ID UNTUK MEMBEDAKAN REKENING YANG NAMANYA SAMA
  String? selectedRekeningId;
  String selectedRekeningNama = ''; // Hanya untuk tampilan UI & sinkronisasi

  String kategoriPengirim = 'BANK';
  String selectedBank = 'BRI';
  String selectedEwallet = 'DANA';
  String metodeAdmin = 'TRANSFER';

  bool _isOverLimit = false;
  bool _isConnected = true;
  late StreamSubscription _connectivitySubscription;

  // --- MENGGANTI LIST MANUAL DENGAN LIST DINAMIS DARI DATABASE ---
  List<Map<String, dynamic>> dbBankList = [
    {'nama': 'LAINNYA', 'kategori': 'BANK', 'logo': ''},
  ];
  List<Map<String, dynamic>> dbEwalletList = [
    {'nama': 'LAINNYA', 'kategori': 'E-WALLET', 'logo': ''},
  ];

  StreamSubscription<QuerySnapshot>? _semuaRekeningSub;

  @override
  void initState() {
    super.initState();
    amountController.addListener(_hitungOtomatisAdmin);
    _initConnectivity();
    _listenSemuaRekening(); // Memanggil data pengirim dari database
  }

  @override
  void dispose() {
    _semuaRekeningSub?.cancel(); // Matikan listener database
    _connectivitySubscription.cancel();
    amountController.removeListener(_hitungOtomatisAdmin);
    amountController.dispose();
    adminController.dispose();
    bankOwnerController.dispose();
    ewalletPhoneController.dispose();
    manualBankController.dispose();
    manualEwalletController.dispose();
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

  // --- FUNGSI MENGAMBIL DATA BANK & E-WALLET DARI DATABASE ---
  void _listenSemuaRekening() {
    _semuaRekeningSub = FirebaseFirestore.instance
        .collection('semua_rekening')
        .snapshots()
        .listen((snapshot) {
          List<Map<String, dynamic>> tempBank = [];
          List<Map<String, dynamic>> tempEwallet = [];

          for (var doc in snapshot.docs) {
            var data = doc.data();
            String kategori = (data['kategori'] ?? '').toString().toUpperCase();

            if (kategori == 'BANK') {
              tempBank.add(data);
            } else if (kategori == 'E-WALLET') {
              tempEwallet.add(data);
            }
          }

          // Pastikan opsi 'LAINNYA' selalu ada di akhir
          tempBank.add({'nama': 'LAINNYA', 'kategori': 'BANK', 'logo': ''});
          tempEwallet.add({
            'nama': 'LAINNYA',
            'kategori': 'E-WALLET',
            'logo': '',
          });

          if (mounted) {
            setState(() {
              dbBankList = tempBank;
              dbEwalletList = tempEwallet;

              // Sesuaikan pilihan saat ini jika data diperbarui
              if (!dbBankList.any((e) => e['nama'] == selectedBank) &&
                  dbBankList.isNotEmpty) {
                selectedBank = dbBankList.first['nama'];
              }
              if (!dbEwalletList.any((e) => e['nama'] == selectedEwallet) &&
                  dbEwalletList.isNotEmpty) {
                selectedEwallet = dbEwalletList.first['nama'];
              }
            });
          }
        });
  }

  void _hitungOtomatisAdmin() {
    String cleanText = amountController.text.replaceAll(RegExp(r'[^0-9]'), '');

    if (cleanText.isEmpty) {
      setState(() {
        adminController.text = '0';
        _isOverLimit = false;
      });
      return;
    }

    int amount = int.parse(cleanText);
    int adminFee = 0;
    bool overLimit = false;

    if (amount < 50000) {
      adminFee = 2000;
    } else if (amount < 150000) {
      adminFee = 3000;
    } else if (amount < 1500000) {
      adminFee = 5000;
    } else if (amount <= 2500000) {
      adminFee = 10000;
    } else {
      overLimit = true;
    }

    setState(() {
      _isOverLimit = overLimit;
      if (!_isOverLimit) {
        adminController.text = AppFormatters.formatRupiahSingkat(
          adminFee,
        ).replaceAll('k', '000');
      } else {
        adminController.text = '0';
      }
    });
  }

  void _showKonfirmasiDialog() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (selectedRekeningId == null) {
      NotificationHelper.showToast(context, 'Pilih rekening tujuan terlebih dahulu!', isError: false);
      return;
    }

    int amount = int.parse(amountController.text.replaceAll(RegExp(r'[^0-9]'), ''));
    int adminFee = int.parse(adminController.text.replaceAll(RegExp(r'[^0-9]'), ''));
    String detailPengirim = kategoriPengirim == 'BANK' 
      ? '${selectedBank == 'LAINNYA' ? manualBankController.text : selectedBank} - ${bankOwnerController.text}' 
      : '${selectedEwallet == 'LAINNYA' ? manualEwalletController.text : selectedEwallet} - ${ewalletPhoneController.text}';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text('Konfirmasi Transaksi'),
          content: const Text('Pastikan data tarik tunai sudah benar.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
              onPressed: () async {
                Navigator.pop(dialogContext); // Tutup dialog konfirmasi
                try {
                  Map<String, int> saldoChanges = {};

                  // EKSEKUSI DATABASE MENGGUNAKAN DOC ID ASLI AGAR TEPAT SASARAN
                  saldoChanges[selectedRekeningId!] = amount;
                  saldoChanges['LACI'] = -amount;

                  if (metodeAdmin == 'CASH') {
                    saldoChanges['LACI'] = (saldoChanges['LACI'] ?? 0) + adminFee;
                  } else {
                    saldoChanges[selectedRekeningId!] =
                        (saldoChanges[selectedRekeningId!] ?? 0) + adminFee;
                  }

                  final result = await _dbService.eksekusiTransaksiUtama(
                    saldoChanges: saldoChanges,
                    rekeningUtama: selectedRekeningId!, // TARGET DOC ID
                    dataHistori: {
                      'jenis': 'Tarik Tunai',
                      'rekening_tujuan':
                          selectedRekeningNama, // SIMPAN NAMA UNTUK HISTORI STRUK
                      'nominal': amount,
                      'biaya_admin': adminFee,
                      'metode_admin': metodeAdmin,
                      'rekening_admin': metodeAdmin == 'TRANSFER'
                          ? selectedRekeningNama
                          : 'LACI',
                      'kategori_pengirim': kategoriPengirim,
                      'detail_pengirim': detailPengirim,
                    },
                  );

                  if (!mounted) return;
                  Navigator.pop(context, {
                    'status': 'success',
                    'amount': amount,
                    'account': selectedRekeningNama,
                    'detail_pengirim': detailPengirim,
                    'sisa_saldo': result['sisa_saldo'],
                    'cashier_saldo': result['cashier_saldo'],
                    'id_transaksi': result['id_transaksi'],
                  });
                } catch (e) {
                  if (!mounted) return;
                  NotificationHelper.showToast(context, 'Error: $e', isError: true);
                }
              },
              child: const Text('Lanjutkan', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _sinkronisasiDetailPengirim(String val) {
    String upperVal = val.toUpperCase();

    bool isBank = dbBankList.any(
      (e) => e['nama'].toString().toUpperCase() == upperVal,
    );
    bool isEwallet = dbEwalletList.any(
      (e) => e['nama'].toString().toUpperCase() == upperVal,
    );

    if (isBank) {
      kategoriPengirim = 'BANK';
      selectedBank = dbBankList.firstWhere(
        (e) => e['nama'].toString().toUpperCase() == upperVal,
      )['nama'];
    } else if (isEwallet) {
      kategoriPengirim = 'E-WALLET';
      selectedEwallet = dbEwalletList.firstWhere(
        (e) => e['nama'].toString().toUpperCase() == upperVal,
      )['nama'];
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
              // Pusatkan di tengah layar PC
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
                                    'TARIK TUNAI',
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
                                      'Tidak ada internet! Transaksi dihentikan.',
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
                            text: 'Nominal Tarik Tunai',
                            isBold: true,
                          ),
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

                          if (_isOverLimit)
                            const Padding(
                              padding: EdgeInsets.only(top: 8, left: 10),
                              child: Text(
                                '❌ Maksimal transaksi Rp 2.500.000!',
                                style: TextStyle(
                                  color: AppColors.warning,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),

                          const SizedBox(height: 20),

                          const CustomLabel(text: 'Tujuan Saldo Masuk'),

                          // --- STREAMBUILDER UNTUK REKENING TUJUAN ---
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
                                    'Memuat data dari database...',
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
                                String upperNama = nama.toUpperCase();
                                bool inBankList = dbBankList.any(
                                  (e) =>
                                      e['nama'].toString().toUpperCase() ==
                                      upperNama,
                                );
                                bool inEwalletList = dbEwalletList.any(
                                  (e) =>
                                      e['nama'].toString().toUpperCase() ==
                                      upperNama,
                                );

                                if (kategori == 'BANK' ||
                                    kategori == 'E-WALLET') {
                                  isTarget = true;
                                } else if (kategori.isEmpty) {
                                  if (inBankList || inEwalletList) {
                                    if (upperNama != 'LAINNYA') isTarget = true;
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
                                    'Belum ada rekening terdaftar.',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey,
                                    ),
                                  ),
                                );
                              }

                              // Set nilai default ke ID pertama jika kosong atau tidak valid
                              if (selectedRekeningId == null ||
                                  !validRekeningDocs.any(
                                    (d) => d.id == selectedRekeningId,
                                  )) {
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  if (mounted) {
                                    setState(() {
                                      selectedRekeningId =
                                          validRekeningDocs.first.id;
                                      selectedRekeningNama =
                                          (validRekeningDocs.first.data()
                                              as Map<
                                                String,
                                                dynamic
                                              >)['nama'] ??
                                          '';
                                      _sinkronisasiDetailPengirim(
                                        selectedRekeningNama,
                                      );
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
                                          (d) => d.id == selectedRekeningId,
                                        )
                                        ? selectedRekeningId
                                        : null,
                                    isExpanded: true,
                                    icon: const Icon(
                                      Icons.arrow_drop_down,
                                      color: Colors.black,
                                      size: 30,
                                    ),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black,
                                    ),
                                    items: validRekeningDocs.map((doc) {
                                      var data =
                                          doc.data() as Map<String, dynamic>;
                                      String nama = data['nama'] ?? '';
                                      String an = data['a.n'] ?? '';

                                      // GABUNGKAN NAMA BANK DAN PEMILIK AGAR BISA DIBEDAKAN (Misal: BRI (Ruth))
                                      String labelRekening = an.isNotEmpty
                                          ? '$nama ($an)'
                                          : nama;

                                      // MENGAMBIL LOGO DARI DATABASE ATAU JIKA KOSONG FALLBACK KE NAMA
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
                                              width: 30,
                                              height: 30,
                                              errorBuilder: (c, err, s) =>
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
                                        selectedRekeningId = val!;
                                        var selectedDoc = validRekeningDocs
                                            .firstWhere((d) => d.id == val);
                                        selectedRekeningNama =
                                            (selectedDoc.data()
                                                as Map<
                                                  String,
                                                  dynamic
                                                >)['nama'] ??
                                            '';
                                        _sinkronisasiDetailPengirim(
                                          selectedRekeningNama,
                                        );
                                      });
                                    },
                                  ),
                                ),
                              );
                            },
                          ),

                          const SizedBox(height: 35),

                          const CustomLabel(
                            text: 'BIAYA ADMIN / JASA',
                            isBold: true,
                          ),
                          const SizedBox(height: 10),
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
                          const SizedBox(height: 15),
                          Row(
                            children: [
                              CustomPillToggle(
                                title: "CASH",
                                isSelected: metodeAdmin == 'CASH',
                                onTap: () =>
                                    setState(() => metodeAdmin = 'CASH'),
                              ),
                              const SizedBox(width: 12),
                              CustomPillToggle(
                                title: "TRANSFER",
                                isSelected: metodeAdmin == 'TRANSFER',
                                onTap: () =>
                                    setState(() => metodeAdmin = 'TRANSFER'),
                              ),
                            ],
                          ),
                          if (metodeAdmin == 'TRANSFER') ...[
                            const SizedBox(height: 12),
                            Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: Text(
                                'ℹ️ Admin otomatis ditransfer ke rekening: $selectedRekeningNama',
                                style: const TextStyle(
                                  color: Colors.yellowAccent,
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],

                          const SizedBox(height: 35),

                          const CustomLabel(
                            text: 'DATA DETAIL PENGIRIM',
                            isBold: true,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              CustomPillToggle(
                                title: "BANK",
                                isSelected: kategoriPengirim == 'BANK',
                                onTap: () =>
                                    setState(() => kategoriPengirim = 'BANK'),
                              ),
                              const SizedBox(width: 12),
                              CustomPillToggle(
                                title: "E-WALLET",
                                isSelected: kategoriPengirim == 'E-WALLET',
                                onTap: () => setState(
                                  () => kategoriPengirim = 'E-WALLET',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 25),

                          if (kategoriPengirim == 'BANK') ...[
                            const CustomLabel(text: 'Pilih Bank Pengirim'),
                            Container(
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
                                      dbBankList.any(
                                        (e) => e['nama'] == selectedBank,
                                      )
                                      ? selectedBank
                                      : (dbBankList.isNotEmpty
                                            ? dbBankList.first['nama']
                                            : null),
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
                                  items: dbBankList.map((e) {
                                    String namaBank = e['nama'];
                                    String logoDb = (e['logo'] ?? '')
                                        .toString();
                                    String logoPath =
                                        'assets/logos/${logoDb.isNotEmpty ? logoDb : '${namaBank.toLowerCase().replaceAll(" ", "")}_round.png'}';

                                    return DropdownMenuItem(
                                      value: namaBank,
                                      child: Row(
                                        children: [
                                          namaBank == 'LAINNYA'
                                              ? const Icon(
                                                  Icons.more_horiz,
                                                  color: Colors.blueGrey,
                                                )
                                              : Image.asset(
                                                  logoPath,
                                                  width: 32,
                                                  height: 32,
                                                  errorBuilder: (c, err, s) =>
                                                      const Icon(
                                                        Icons.account_balance,
                                                        color: Colors.grey,
                                                      ),
                                                ),
                                          const SizedBox(width: 12),
                                          Text(namaBank),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() {
                                        selectedBank = val;
                                      });
                                    }
                                  },
                                ),
                              ),
                            ),
                            if (selectedBank == 'LAINNYA') ...[
                              const SizedBox(height: 20),
                              const CustomLabel(text: 'Nama Bank Manual'),
                              TextFormField(
                                controller: manualBankController,
                                textCapitalization:
                                    TextCapitalization.characters,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Ketik nama bank...',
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
                                    (kategoriPengirim == 'BANK' &&
                                        selectedBank == 'LAINNYA' &&
                                        (value == null || value.isEmpty))
                                    ? 'Wajib diisi'
                                    : null,
                              ),
                            ],
                            const SizedBox(height: 20),
                            const CustomLabel(text: 'Nama Pemilik Rekening'),
                            TextFormField(
                              controller: bankOwnerController,
                              textCapitalization: TextCapitalization.words,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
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
                                  (kategoriPengirim == 'BANK' &&
                                      (value == null || value.isEmpty))
                                  ? 'Wajib diisi'
                                  : null,
                            ),
                          ],

                          if (kategoriPengirim == 'E-WALLET') ...[
                            const CustomLabel(text: 'Jenis E-Wallet'),
                            Container(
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
                                      dbEwalletList.any(
                                        (e) => e['nama'] == selectedEwallet,
                                      )
                                      ? selectedEwallet
                                      : (dbEwalletList.isNotEmpty
                                            ? dbEwalletList.first['nama']
                                            : null),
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
                                  items: dbEwalletList.map((e) {
                                    String namaEwallet = e['nama'];
                                    String logoDb = (e['logo'] ?? '')
                                        .toString();
                                    String logoPath =
                                        'assets/logos/${logoDb.isNotEmpty ? logoDb : '${namaEwallet.toLowerCase().replaceAll(" ", "")}_round.png'}';

                                    return DropdownMenuItem(
                                      value: namaEwallet,
                                      child: Row(
                                        children: [
                                          namaEwallet == 'LAINNYA'
                                              ? const Icon(
                                                  Icons.more_horiz,
                                                  color: Colors.blueGrey,
                                                )
                                              : Image.asset(
                                                  logoPath,
                                                  width: 32,
                                                  height: 32,
                                                  errorBuilder: (c, err, s) =>
                                                      const Icon(
                                                        Icons
                                                            .account_balance_wallet,
                                                        color: Colors.grey,
                                                      ),
                                                ),
                                          const SizedBox(width: 12),
                                          Text(namaEwallet),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() {
                                        selectedEwallet = val;
                                      });
                                    }
                                  },
                                ),
                              ),
                            ),
                            if (selectedEwallet == 'LAINNYA') ...[
                              const SizedBox(height: 20),
                              const CustomLabel(text: 'Jenis E-Wallet Manual'),
                              TextFormField(
                                controller: manualEwalletController,
                                textCapitalization:
                                    TextCapitalization.characters,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Ketik jenis e-wallet...',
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
                                    (kategoriPengirim == 'E-WALLET' &&
                                        selectedEwallet == 'LAINNYA' &&
                                        (value == null || value.isEmpty))
                                    ? 'Wajib diisi'
                                    : null,
                              ),
                            ],
                            const SizedBox(height: 20),
                            const CustomLabel(text: 'Nomor HP Akun E-Wallet'),
                            TextFormField(
                              controller: ewalletPhoneController,
                              keyboardType: TextInputType.phone,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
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
                                  (kategoriPengirim == 'E-WALLET' &&
                                      (value == null || value.isEmpty))
                                  ? 'Wajib diisi'
                                  : null,
                            ),
                          ],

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



