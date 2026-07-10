import 'dart:math';
import 'dart:async';
import 'package:flutter/material.dart';
import '../core/notification_helper.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../core/responsive_helper.dart';
import 'struk_dialog.dart';

class ManajemenRekeningPage extends StatefulWidget {
  const ManajemenRekeningPage({super.key});

  @override
  State<ManajemenRekeningPage> createState() => _ManajemenRekeningPageState();
}

class _ManajemenRekeningPageState extends State<ManajemenRekeningPage> {
  String _selectedCategory = 'CASH';
  final List<String> _categories = ['BANK', 'E-WALLET', 'CASH', 'M-KIOS'];

  final TextEditingController _namaCtrl = TextEditingController();
  final TextEditingController _pemilikCtrl = TextEditingController();
  final TextEditingController _nomorCtrl = TextEditingController();
  final TextEditingController _saldoCtrl = TextEditingController();

  // --- STATE SEMUA REKENING DINAMIS DARI DATABASE ---
  List<Map<String, dynamic>> dbSemuaRekeningList = [];
  StreamSubscription<QuerySnapshot>? _semuaRekeningSub;
  bool _isLaciChecked = false; // Flag agar pengecekan LACI hanya berjalan 1x

  @override
  void initState() {
    super.initState();
    _listenSemuaRekening(); // Mengambil template rekening saat halaman dibuka
    _checkLaciAccount(); // Mencegah toko beroperasi tanpa rekening LACI
  }

  @override
  void dispose() {
    _semuaRekeningSub?.cancel();
    _namaCtrl.dispose();
    _pemilikCtrl.dispose();
    _nomorCtrl.dispose();
    _saldoCtrl.dispose();
    super.dispose();
  }

  String _formatRupiah(num value) {
    return value
        .toStringAsFixed(0)
        .replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
  }

  // =========================================================================
  // --- FUNGSI WAJIB SETUP REKENING LACI ---
  // =========================================================================
  Future<void> _checkLaciAccount() async {
    if (_isLaciChecked) return;
    _isLaciChecked = true;

    try {
      var snapshot = await FirebaseFirestore.instance
          .collection('rekening')
          .where('kategori', isEqualTo: 'CASH')
          .where('nama', isEqualTo: 'LACI')
          .limit(1)
          .get();

      // Jika kosong, paksa user untuk membuat rekening LACI terlebih dahulu
      if (snapshot.docs.isEmpty) {
        if (mounted) {
          _showLaciCreationDialog();
        }
      }
    } catch (e) {
      debugPrint('Error check LACI: $e');
    }
  }

  void _showLaciCreationDialog() {
    final TextEditingController saldoAwalCtrl = TextEditingController();

    showDialog(
      context: context,
      barrierDismissible: false, // Tidak bisa ditutup dengan klik luar
      builder: (ctx) {
        return PopScope(
          canPop: false, // Mencegah tombol back / geser kembali di HP
          child: AlertDialog(
            backgroundColor: const Color(0xFF8B3A62),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Row(
              children: [
                Icon(Icons.point_of_sale, color: Colors.white),
                SizedBox(width: 8),
                Text(
                  'Setup Rekening Utama',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Aplikasi membutuhkan Rekening Kasir (LACI) sebagai wadah utama uang fisik. Silakan masukkan uang modal (saldo awal) laci kasir saat ini.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Saldo Awal Laci (Rp)',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: saldoAwalCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    CurrencyInputFormatter(),
                  ],
                  style: const TextStyle(fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    prefixText: 'Rp ',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(15),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1ABC9C),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () async {
                  String saldoStr = saldoAwalCtrl.text.replaceAll(
                    RegExp(r'[^0-9]'),
                    '',
                  );
                  int saldoAwal = saldoStr.isEmpty ? 0 : int.parse(saldoStr);

                  showDialog(
                    context: ctx,
                    barrierDismissible: false,
                    builder: (c) => const Center(
                      child: CircularProgressIndicator(color: Colors.white),
                    ),
                  );

                  try {
                    await FirebaseFirestore.instance
                        .collection('rekening')
                        .add({
                          'kategori': 'CASH',
                          'nama': 'LACI',
                          'a.n': 'Kasir / Toko',
                          'nomor': '-',
                          'saldo': saldoAwal,
                          'logo': 'laci.png',
                          'waktu_update': FieldValue.serverTimestamp(),
                        });

                    if (!ctx.mounted) return;
                    Navigator.pop(ctx); // Tutup loading
                    Navigator.pop(ctx); // Tutup dialog setup

                    NotificationHelper.showToast(ctx, 'Rekening LACI berhasil dibuat!', isError: false);
                  } catch (e) {
                    if (!ctx.mounted) return;
                    Navigator.pop(ctx);
                    NotificationHelper.showToast(ctx, 'Error: $e', isError: true);
                  }
                },
                child: const Text(
                  'BUAT LACI SEKARANG',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- FUNGSI MENGAMBIL SEMUA REKENING DARI DATABASE ---
  void _listenSemuaRekening() {
    _semuaRekeningSub = FirebaseFirestore.instance
        .collection('semua_rekening')
        .snapshots()
        .listen((snapshot) {
          List<Map<String, dynamic>> temp = [];
          for (var doc in snapshot.docs) {
            temp.add(doc.data());
          }
          if (mounted) {
            setState(() {
              dbSemuaRekeningList = temp;
            });
          }
        });
  }

  // --- FUNGSI FILTER OPSI BERDASARKAN KATEGORI ---
  List<Map<String, dynamic>> _getOptionsForCategory(String cat) {
    List<Map<String, dynamic>> list = dbSemuaRekeningList
        .where((e) => (e['kategori'] ?? '').toString().toUpperCase() == cat)
        .toList();

    // Fallback manual jika database kosong untuk kategori tertentu
    if (list.isEmpty) {
      if (cat == 'BANK') {
        list = [
          {'nama': 'BRI', 'logo': 'bri.png'},
        ];
      } else if (cat == 'E-WALLET') {
        list = [
          {'nama': 'DANA', 'logo': 'dana.png'},
        ];
      } else if (cat == 'CASH') {
        list = [
          {'nama': 'LACI', 'logo': 'laci.png'},
        ];
      } else if (cat == 'M-KIOS') {
        list = [
          {'nama': 'BUKU AGENT', 'logo': 'bukuagent.png'},
        ];
      }
    }

    // Selalu tambahkan opsi LAINNYA di akhir
    list.add({'nama': 'LAINNYA', 'logo': ''});
    return list;
  }

  // =========================================================================
  // --- FUNGSI BANTUAN: ANTI-SPAM KLIK & LOADING CERDAS ---
  // =========================================================================
  Future<void> _antiSpamTransition(
    BuildContext ctx,
    VoidCallback action,
  ) async {
    showDialog(
      context: ctx,
      barrierDismissible: false,
      builder: (BuildContext c) =>
          const Center(child: CircularProgressIndicator(color: Colors.white)),
    );
    // Jeda sepersekian detik untuk memproses memori / mencegah spam
    await Future.delayed(const Duration(milliseconds: 250));
    if (!ctx.mounted) return;
    Navigator.pop(ctx); // Tutup loading popup
    action(); // Jalankan aksi (buka dialog / halaman baru)
  }

  // =========================================================================
  // --- FUNGSI TRANSFER ANTAR REKENING ---
  // =========================================================================
  void _showTransferDialog(DocumentSnapshot sourceDoc) {
    final TextEditingController nominalCtrl = TextEditingController();
    final data = sourceDoc.data() as Map<String, dynamic>;
    final int currentSaldo = data['saldo'] ?? 0;

    final String sourceNama = data['nama'] ?? 'Rekening';
    final String sourceAn = data['a.n'] ?? '';
    final String sourceLengkap = sourceAn.isNotEmpty
        ? '$sourceNama (a.n $sourceAn)'
        : sourceNama;

    // --- LOGIKA MENGAMBIL LOGO SUMBER DARI DATABASE ---
    String sourceLogoDb = (data['logo'] ?? '').toString();
    String sourceLogoPath = sourceLogoDb.isNotEmpty
        ? sourceLogoDb
        : '${sourceNama.toLowerCase().replaceAll(" ", "")}_round.png';
    if (!sourceLogoPath.endsWith('.png') && !sourceLogoPath.endsWith('.jpg')) {
      sourceLogoPath += '.png';
    }

    String? selectedDestId;
    String selectedDestNama = '';

    showDialog(
      context: context,
      builder: (ctxInput) {
        return StatefulBuilder(
          builder: (contextDialog, setStateDialog) {
            int inputNominal = 0;
            String cleanText = nominalCtrl.text.replaceAll(
              RegExp(r'[^0-9]'),
              '',
            );
            if (cleanText.isNotEmpty) {
              inputNominal = int.parse(cleanText);
            }
            int estimasiSaldo = currentSaldo - inputNominal;

            return Dialog(
              backgroundColor: const Color(0xFF8B3A62),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.swap_horiz,
                            color: Colors.blueAccent,
                            size: 28,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'TRANSFER SALDO',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      const Text(
                        'Dari Rekening Sumber:',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: Colors.white,
                              child: Padding(
                                padding: const EdgeInsets.all(2),
                                child: Image.asset(
                                  'assets/logos/$sourceLogoPath',
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(
                                        Icons.account_balance_wallet,
                                        color: Colors.grey,
                                        size: 20,
                                      ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sourceLengkap,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Saldo: ${AppFormatters.formatRupiah(currentSaldo)}',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      const Text(
                        'Ke Rekening Tujuan:',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('rekening')
                            .snapshots(),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            );
                          }
                          var validDocs = snapshot.data!.docs
                              .where((d) => d.id != sourceDoc.id)
                              .toList();
                          if (validDocs.isEmpty) {
                            return const Text(
                              'Tidak ada rekening lain.',
                              style: TextStyle(color: Colors.redAccent),
                            );
                          }

                          if (selectedDestId == null) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              setStateDialog(() {
                                selectedDestId = validDocs.first.id;
                                var d =
                                    validDocs.first.data()
                                        as Map<String, dynamic>;
                                String n = d['nama'] ?? '';
                                String a = d['a.n'] ?? '';
                                selectedDestNama = a.isNotEmpty
                                    ? '$n (a.n $a)'
                                    : n;
                              });
                            });
                          }

                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value:
                                    validDocs.any((d) => d.id == selectedDestId)
                                    ? selectedDestId
                                    : null,
                                isExpanded: true,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black,
                                ),
                                items: validDocs.map((doc) {
                                  var d = doc.data() as Map<String, dynamic>;
                                  String n = d['nama'] ?? '';
                                  String a = d['a.n'] ?? '';
                                  String l = a.isNotEmpty ? '$n (a.n $a)' : n;

                                  // --- LOGIKA MENGAMBIL LOGO TUJUAN DARI DATABASE ---
                                  String logoDb = (d['logo'] ?? '').toString();
                                  String destLogoPath = logoDb.isNotEmpty
                                      ? logoDb
                                      : '${n.toLowerCase().replaceAll(" ", "")}_round.png';
                                  if (!destLogoPath.endsWith('.png') &&
                                      !destLogoPath.endsWith('.jpg')) {
                                    destLogoPath += '.png';
                                  }

                                  return DropdownMenuItem(
                                    value: doc.id,
                                    child: Row(
                                      children: [
                                        Image.asset(
                                          'assets/logos/$destLogoPath',
                                          width: 24,
                                          height: 24,
                                          errorBuilder:
                                              (
                                                context,
                                                error,
                                                stackTrace,
                                              ) => const Icon(
                                                Icons.account_balance_wallet,
                                                color: Colors.grey,
                                                size: 24,
                                              ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            l,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                                onChanged: (val) {
                                  setStateDialog(() {
                                    selectedDestId = val;
                                    var d =
                                        validDocs
                                                .firstWhere(
                                                  (doc) => doc.id == val,
                                                )
                                                .data()
                                            as Map<String, dynamic>;
                                    String n = d['nama'] ?? '';
                                    String a = d['a.n'] ?? '';
                                    selectedDestNama = a.isNotEmpty
                                        ? '$n (a.n $a)'
                                        : n;
                                  });
                                },
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),

                      const Text(
                        'Nominal Transfer (Rp)',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: nominalCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          CurrencyInputFormatter(),
                        ],
                        onChanged: (val) => setStateDialog(() {}),
                        decoration: InputDecoration(
                          prefixText: 'Rp ',
                          prefixStyle: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Sisa Saldo Sumber:',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            estimasiSaldo < 0
                                ? 'Saldo Kurang!'
                                : AppFormatters.formatRupiah(estimasiSaldo),
                            style: TextStyle(
                              color: estimasiSaldo < 0
                                  ? Colors.redAccent
                                  : Colors.yellowAccent,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctxInput),
                            child: const Text(
                              'Batal',
                              style: TextStyle(
                                color: Colors.white54,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blueAccent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () async {
                              if (inputNominal <= 0) return;
                              if (inputNominal > currentSaldo) {
    if (!mounted) return;
                                NotificationHelper.showToast(context, 
                                      'Saldo sumber tidak mencukupi!', isError: true);
                                return;
                              }
                              if (selectedDestId == null) {
    if (!mounted) return;
                                NotificationHelper.showToast(context, 'Pilih rekening tujuan!', isError: true);
                                return;
                              }

                              // LOADING CERDAS ANTI-SPAM
                              showDialog(
                                context: ctxInput,
                                barrierDismissible: false,
                                builder: (c) => const Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                  ),
                                ),
                              );
                              await Future.delayed(
                                const Duration(milliseconds: 250),
                              );
                              if (!ctxInput.mounted) return;
                              Navigator.pop(ctxInput);

                              Navigator.pop(ctxInput);
                              _showKonfirmasiTransfer(
                                sourceDoc.id,
                                selectedDestId!,
                                inputNominal,
                                sourceLengkap,
                                selectedDestNama,
                                estimasiSaldo,
                              );
                            },
                            child: const Text(
                              'LANJUTKAN',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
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

  void _showKonfirmasiTransfer(
    String sourceId,
    String destId,
    int nominal,
    String sourceName,
    String destName,
    int estimasiSaldo,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctxConfirm) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.swap_horiz, color: Colors.blueAccent),
            SizedBox(width: 10),
            Text(
              'Konfirmasi Transfer',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pastikan data transfer antar rekening sudah benar.',
              style: TextStyle(color: Colors.grey),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Sumber'),
                      Expanded(
                        child: Text(
                          sourceName,
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Tujuan'),
                      Expanded(
                        child: Text(
                          destName,
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Nominal',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        AppFormatters.formatRupiah(nominal),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.blueAccent,
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Sisa Saldo Sumber'),
                      Text(
                        AppFormatters.formatRupiah(estimasiSaldo),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctxConfirm),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blueAccent),
            onPressed: () {
              Navigator.pop(ctxConfirm);
              _prosesEksekusiTransfer(
                sourceId,
                destId,
                nominal,
                sourceName,
                destName,
                estimasiSaldo,
              );
            },
            child: const Text(
              'TRANSFER',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _prosesEksekusiTransfer(
    String sourceId,
    String destId,
    int nominal,
    String sourceName,
    String destName,
    int saldoAkhirSumber,
  ) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctxLoading) =>
          const Center(child: CircularProgressIndicator(color: Colors.white)),
    );

    try {
      String txId =
          'TRX${Random().nextInt(99999999).toString().padLeft(8, '0')}';

      WriteBatch batch = FirebaseFirestore.instance.batch();

      // 1. Kurangi Saldo Sumber
      DocumentReference sourceRef = FirebaseFirestore.instance
          .collection('rekening')
          .doc(sourceId);
      batch.update(sourceRef, {
        'saldo': saldoAkhirSumber,
        'waktu_update': FieldValue.serverTimestamp(),
      });

      // 2. Tambah Saldo Tujuan
      DocumentReference destRef = FirebaseFirestore.instance
          .collection('rekening')
          .doc(destId);
      batch.update(destRef, {
        'saldo': FieldValue.increment(nominal),
        'waktu_update': FieldValue.serverTimestamp(),
      });

      // 3. CATAT HISTORI TRANSAKSI
      DocumentReference txRef = FirebaseFirestore.instance
          .collection('transaksi')
          .doc(txId);
      batch.set(txRef, {
        'waktu': FieldValue.serverTimestamp(),
        'jenis': 'Transfer Saldo',
        'nominal': nominal,
        'rekening_sumber': sourceName,
        'rekening_tujuan': destName,
        'detail_pengirim': 'Transfer ke $destName',
        'biaya_admin': 0,
        'sisa_saldo': saldoAkhirSumber,
      });

      await batch.commit();

      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      showReceiptPopup(
        context,
        nominal,
        destName,
        sourceName,
        jenisTransaksi: 'Transfer Saldo',
        sisaSaldo: saldoAkhirSumber,
        idTransaksi: txId,
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
    if (!mounted) return;
      NotificationHelper.showToast(context, 'Gagal melakukan transfer: $e', isError: true);
    }
  }

  // =========================================================================
  // --- FUNGSI ISI & TARIK SALDO MANUAL ---
  // =========================================================================
  void _showIsiTarikSaldoDialog(DocumentSnapshot doc, bool isIsi) {
    final TextEditingController nominalCtrl = TextEditingController();
    final data = doc.data() as Map<String, dynamic>;
    final int currentSaldo = data['saldo'] ?? 0;

    final String namaRekening = data['nama'] ?? 'Rekening';
    final String an = data['a.n'] ?? '';
    final String namaLengkap = an.isNotEmpty
        ? '$namaRekening (a.n $an)'
        : namaRekening;

    String selectedPengeluaran = 'Modal Usaha';
    final List<String> opsiPengeluaran = [
      'Modal Usaha',
      'Kantong Pribadi',
      'Penggajian',
      'Lain-lain',
    ];

    showDialog(
      context: context,
      builder: (ctxInput) {
        return StatefulBuilder(
          builder: (contextDialog, setStateDialog) {
            int inputNominal = 0;
            String cleanText = nominalCtrl.text.replaceAll(
              RegExp(r'[^0-9]'),
              '',
            );
            if (cleanText.isNotEmpty) {
              inputNominal = int.parse(cleanText);
            }

            int estimasiSaldo = isIsi
                ? currentSaldo + inputNominal
                : currentSaldo - inputNominal;

            return Dialog(
              backgroundColor: const Color(0xFF8B3A62),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isIsi ? Icons.add_circle : Icons.remove_circle,
                            color: isIsi
                                ? Colors.greenAccent
                                : Colors.redAccent,
                            size: 28,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            isIsi ? 'ISI SALDO' : 'TARIK SALDO',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 20,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      Text(
                        namaLengkap,
                        style: const TextStyle(
                          fontSize: 16,
                          color: Colors.white70,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.black26,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Saldo Saat Ini:',
                              style: TextStyle(
                                color: Colors.white54,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              AppFormatters.formatRupiah(currentSaldo),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      Text(
                        isIsi ? 'Nominal Masuk (Rp)' : 'Nominal Keluar (Rp)',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),

                      TextFormField(
                        controller: nominalCtrl,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          CurrencyInputFormatter(),
                        ],
                        onChanged: (val) => setStateDialog(() {}),
                        decoration: InputDecoration(
                          prefixText: 'Rp ',
                          prefixStyle: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),

                      if (!isIsi) ...[
                        const SizedBox(height: 16),
                        const Text(
                          'Tujuan Penarikan',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: selectedPengeluaran,
                              isExpanded: true,
                              icon: const Icon(
                                Icons.arrow_drop_down,
                                color: Colors.black,
                              ),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                              items: opsiPengeluaran
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(e),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) {
                                setStateDialog(
                                  () => selectedPengeluaran = val!,
                                );
                              },
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Estimasi Saldo:',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            estimasiSaldo < 0
                                ? 'Saldo Kurang!'
                                : AppFormatters.formatRupiah(estimasiSaldo),
                            style: TextStyle(
                              color: estimasiSaldo < 0
                                  ? Colors.redAccent
                                  : Colors.yellowAccent,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctxInput),
                            child: const Text(
                              'Batal',
                              style: TextStyle(
                                color: Colors.white54,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isIsi
                                  ? const Color(0xFF1ABC9C)
                                  : Colors.redAccent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () async {
                              if (inputNominal <= 0) return;
                              if (!isIsi && inputNominal > currentSaldo) {
    if (!mounted) return;
                                NotificationHelper.showToast(context, 'Saldo tidak mencukupi!', isError: true);
                                return;
                              }

                              showDialog(
                                context: ctxInput,
                                barrierDismissible: false,
                                builder: (c) => const Center(
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                  ),
                                ),
                              );
                              await Future.delayed(
                                const Duration(milliseconds: 250),
                              );
                              if (!ctxInput.mounted) return;
                              Navigator.pop(ctxInput);

                              Navigator.pop(ctxInput);
                              _showKonfirmasiIsiTarik(
                                doc,
                                inputNominal,
                                isIsi,
                                namaLengkap,
                                estimasiSaldo,
                                selectedPengeluaran,
                              );
                            },
                            child: const Text(
                              'LANJUTKAN',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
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

  void _showKonfirmasiIsiTarik(
    DocumentSnapshot doc,
    int nominal,
    bool isIsi,
    String namaLengkap,
    int estimasiSaldo,
    String jenisPengeluaran,
  ) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctxConfirm) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.assignment_turned_in, color: AppColors.primary),
            SizedBox(width: 10),
            Text('Konfirmasi', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pastikan nominal penyesuaian saldo sudah benar.',
              style: TextStyle(color: Colors.grey),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Jenis'),
                      Text(
                        isIsi ? 'Isi Saldo' : 'Tarik Saldo',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Rekening'),
                      Expanded(
                        child: Text(
                          namaLengkap,
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Nominal',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        AppFormatters.formatRupiah(nominal),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: isIsi ? Colors.green : Colors.red,
                        ),
                      ),
                    ],
                  ),

                  if (!isIsi) ...[
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Alasan Penarikan'),
                        Text(
                          jenisPengeluaran,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blueGrey,
                          ),
                        ),
                      ],
                    ),
                  ],

                  const Divider(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Saldo Akhir'),
                      Text(
                        AppFormatters.formatRupiah(estimasiSaldo),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctxConfirm),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () {
              Navigator.pop(ctxConfirm);
              _prosesEksekusiIsiTarik(
                doc,
                nominal,
                isIsi,
                namaLengkap,
                estimasiSaldo,
                jenisPengeluaran,
              );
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
      ),
    );
  }

  Future<void> _prosesEksekusiIsiTarik(
    DocumentSnapshot doc,
    int nominal,
    bool isIsi,
    String namaLengkap,
    int saldoAkhir,
    String jenisPengeluaran,
  ) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctxLoading) =>
          const Center(child: CircularProgressIndicator(color: Colors.white)),
    );

    try {
      String txId =
          'TRX${Random().nextInt(99999999).toString().padLeft(8, '0')}';

      WriteBatch batch = FirebaseFirestore.instance.batch();

      // Update Saldo Rekening
      DocumentReference rekRef = FirebaseFirestore.instance
          .collection('rekening')
          .doc(doc.id);
      batch.update(rekRef, {
        'saldo': saldoAkhir,
        'waktu_update': FieldValue.serverTimestamp(),
      });

      // Data Transaksi
      Map<String, dynamic> txData = {
        'waktu': FieldValue.serverTimestamp(),
        'jenis': isIsi ? 'Isi Saldo' : 'Tarik Saldo',
        'nominal': nominal,
        'rekening_tujuan': isIsi ? namaLengkap : '-',
        'rekening_sumber': !isIsi ? namaLengkap : '-',
        'detail_tujuan': isIsi ? 'Penyesuaian Saldo Manual' : '-',
        'detail_pengirim': !isIsi ? 'Penyesuaian Saldo Manual' : '-',
        'biaya_admin': 0,
        'sisa_saldo': saldoAkhir,
      };

      if (!isIsi) {
        txData['jenis_pengeluaran'] = jenisPengeluaran;
      }

      DocumentReference txRef = FirebaseFirestore.instance
          .collection('transaksi')
          .doc(txId);
      batch.set(txRef, txData);

      await batch.commit();

      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();

      showReceiptPopup(
        context,
        nominal,
        namaLengkap,
        'Penyesuaian Saldo Manual',
        jenisTransaksi: isIsi ? 'Isi Saldo' : 'Tarik Saldo',
        sisaSaldo: saldoAkhir,
        idTransaksi: txId,
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
    if (!mounted) return;
      NotificationHelper.showToast(context, 'Gagal memperbarui saldo: $e', isError: true);
    }
  }

  // =========================================================================
  // --- FUNGSI HAPUS REKENING (AMAN / CEK SALDO MENGGUNAKAN POPUP) ---
  // =========================================================================
  void _handleDeleteAccount(BuildContext context, DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final int saldo = data['saldo'] ?? 0;
    final String nama = data['nama'] ?? 'Rekening';

    // 1. Blokir jika saldo tidak tepat 0 (bisa positif atau minus)
    if (saldo != 0) {
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.redAccent),
              SizedBox(width: 8),
              Text(
                'Gagal Menghapus',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ],
          ),
          content: Text(
            'Rekening "$nama" tidak dapat dihapus karena saldo saat ini adalah ${AppFormatters.formatRupiah(saldo)}.\n\nSaldo harus tepat Rp 0 sebelum rekening dapat dihapus secara permanen.',
            style: const TextStyle(height: 1.4),
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text(
                'Tutup',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
      return;
    }

    // 2. Munculkan popup konfirmasi jika saldo Rp 0
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            SizedBox(width: 8),
            Text(
              'Hapus Rekening',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus rekening "$nama" secara permanen?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Batal',
              style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              Navigator.pop(ctx);
              await _prosesHapusRekening(doc.id);
            },
            child: const Text(
              'Ya, Hapus',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _prosesHapusRekening(String docId) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) =>
          const Center(child: CircularProgressIndicator(color: Colors.white)),
    );

    try {
      await FirebaseFirestore.instance
          .collection('rekening')
          .doc(docId)
          .delete();
      if (!mounted) return;
      Navigator.pop(context); // Tutup loading
    if (!mounted) return;

      NotificationHelper.showToast(context, 'Rekening berhasil dihapus', isError: false);
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
    if (!mounted) return;
      NotificationHelper.showToast(context, 'Gagal menghapus rekening: $e', isError: true);
    }
  }

  // =========================================================================
  // --- DIALOG FORM CRUD (TAMBAH / EDIT) DENGAN DATABASE DINAMIS ---
  // =========================================================================
  void _showFormDialog({DocumentSnapshot? doc}) {
    bool isEdit = doc != null;
    String kategoriForm = _selectedCategory;

    // Filter Kategori: Jika Tambah Baru, sembunyikan 'CASH' dari opsi Dropdown
    List<String> formCategories = _categories.where((c) {
      if (!isEdit && c == 'CASH') return false;
      return true;
    }).toList();

    // Jika user mengklik Tambah Baru saat berada di tab CASH, otomatis pindahkan formnya ke BANK
    if (!isEdit && kategoriForm == 'CASH') {
      kategoriForm = 'BANK';
    }

    // Ambil opsi dari list yang difilter dari database
    List<Map<String, dynamic>> currentOptions = _getOptionsForCategory(
      kategoriForm,
    );
    String selectedPredefined = currentOptions.first['nama'];
    bool isLainnya = false;

    if (isEdit) {
      var data = doc.data() as Map<String, dynamic>;
      kategoriForm = data['kategori'] ?? 'BANK';
      if (!_categories.contains(kategoriForm)) kategoriForm = 'BANK';

      // Update opsi agar dropdown sesuai dengan kategori yang sedang di-edit
      currentOptions = _getOptionsForCategory(kategoriForm);

      _namaCtrl.text = data['nama'] ?? doc.id;
      _pemilikCtrl.text = data['a.n'] ?? '';
      _nomorCtrl.text = (data['nomor'] ?? '').toString();
    } else {
      currentOptions = _getOptionsForCategory(kategoriForm);
      selectedPredefined = currentOptions.first['nama'];
      isLainnya = false;
      _namaCtrl.clear();
      _pemilikCtrl.clear();
      _nomorCtrl.clear();
      _saldoCtrl.clear();
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext modalContext, StateSetter setStateModal) {
            // --- PENENTUAN PROVIDER OTOMATIS JIKA KATEGORI M-KIOS ---
            String currentProvider = '';
            if (kategoriForm == 'M-KIOS') {
              if (isEdit) {
                currentProvider =
                    ((doc.data() as Map<String, dynamic>?)?['provider'] ?? '')
                        .toString();
              } else if (!isLainnya) {
                var matchItem = currentOptions.firstWhere(
                  (e) => e['nama'] == selectedPredefined,
                  orElse: () => <String, dynamic>{},
                );
                currentProvider = (matchItem['provider'] ?? '').toString();
              }
            }

            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(modalContext).viewInsets.bottom,
                top: 24,
                left: 24,
                right: 24,
              ),
              decoration: const BoxDecoration(
                color: Color(0xFF752F4E),
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 50,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.white30,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      isEdit
                          ? 'EDIT INFORMASI REKENING'
                          : 'TAMBAH REKENING BARU',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // KATEGORI DROPDOWN ATAU TEXTFIELD READ-ONLY
                    const Text(
                      'Kategori Rekening',
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (isEdit)
                      TextFormField(
                        initialValue: kategoriForm,
                        readOnly: true,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.grey,
                        ),
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.grey.shade200,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: kategoriForm,
                            isExpanded: true,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                            items: formCategories
                                .map(
                                  (e) => DropdownMenuItem(
                                    value: e,
                                    child: Text(e),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) {
                              setStateModal(() {
                                kategoriForm = val!;
                                currentOptions = _getOptionsForCategory(
                                  kategoriForm,
                                );
                                selectedPredefined =
                                    currentOptions.first['nama'];
                                isLainnya = false;
                                _namaCtrl.clear();
                              });
                            },
                          ),
                        ),
                      ),
                    const SizedBox(height: 15),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Nama Bank / Dompet',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),

                              if (isEdit) ...[
                                TextFormField(
                                  controller: _namaCtrl,
                                  readOnly: true,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Colors.grey,
                                  ),
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: Colors.grey.shade200,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(15),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                              ] else ...[
                                // JIKA TAMBAH BARU: Tampilkan Dropdown Pintar dari semua_rekening
                                Container(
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
                                          currentOptions.any(
                                            (e) =>
                                                e['nama'] == selectedPredefined,
                                          )
                                          ? selectedPredefined
                                          : currentOptions.first['nama'],
                                      isExpanded: true,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                      items: currentOptions.map((item) {
                                        String namaItem = item['nama'];
                                        String logoDb = (item['logo'] ?? '')
                                            .toString();

                                        // Keamanan logo
                                        String logoPath = logoDb.isNotEmpty
                                            ? logoDb
                                            : '${namaItem.toLowerCase().replaceAll(" ", "")}_round.png';
                                        if (!logoPath.endsWith('.png') &&
                                            !logoPath.endsWith('.jpg')) {
                                          logoPath += '.png';
                                        }

                                        return DropdownMenuItem<String>(
                                          value: namaItem,
                                          child: Row(
                                            children: [
                                              if (namaItem != 'LAINNYA') ...[
                                                Image.asset(
                                                  'assets/logos/$logoPath',
                                                  width: 24,
                                                  height: 24,
                                                  errorBuilder:
                                                      (
                                                        context,
                                                        error,
                                                        stackTrace,
                                                      ) => const Icon(
                                                        Icons
                                                            .account_balance_wallet,
                                                        size: 20,
                                                        color: Colors.grey,
                                                      ),
                                                ),
                                                const SizedBox(width: 10),
                                              ] else ...[
                                                const Icon(
                                                  Icons.edit_note,
                                                  size: 20,
                                                  color: Colors.grey,
                                                ),
                                                const SizedBox(width: 10),
                                              ],
                                              Expanded(
                                                child: Text(
                                                  namaItem,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                      onChanged: (val) {
                                        setStateModal(() {
                                          selectedPredefined = val!;
                                          isLainnya = val == 'LAINNYA';
                                          if (!isLainnya) {
                                            _namaCtrl.text = val;
                                          } else {
                                            _namaCtrl.clear();
                                          }
                                        });
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),

                        // --- TAMBAHAN FORM PROVIDER KHUSUS M-KIOS ---
                        if (kategoriForm == 'M-KIOS') ...[
                          const SizedBox(width: 15),
                          Expanded(
                            flex: 4,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Provider',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                TextFormField(
                                  key: ValueKey(currentProvider),
                                  initialValue: currentProvider.isEmpty
                                      ? '-'
                                      : currentProvider.toUpperCase(),
                                  readOnly: true,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                    color: Colors.grey,
                                  ),
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: Colors.grey.shade200,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 12,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(15),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),

                    if (isEdit)
                      const Padding(
                        padding: EdgeInsets.only(top: 4, left: 4),
                        child: Text(
                          'Kategori dan Nama Rekening tidak dapat diubah.',
                          style: TextStyle(
                            color: Colors.orangeAccent,
                            fontSize: 11,
                          ),
                        ),
                      ),

                    if (!isEdit && isLainnya) ...[
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _namaCtrl,
                        textCapitalization: TextCapitalization.characters,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.black,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Ketik manual nama bank / e-wallet...',
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 15),

                    const Text(
                      'Nama Pemilik (A.n)',
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildTextField(
                      _pemilikCtrl,
                      'Contoh: Ruth Benedic',
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 15),

                    const Text(
                      'Nomor Rekening / HP',
                      style: TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildTextField(
                      _nomorCtrl,
                      'Contoh: 0812345...',
                      isNumber: true,
                    ),
                    const SizedBox(height: 15),

                    if (!isEdit) ...[
                      const Text(
                        'Saldo Awal (Rp)',
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildTextField(
                        _saldoCtrl,
                        '0',
                        isNumber: true,
                        isCurrency: true,
                      ),
                      const SizedBox(height: 15),
                    ] else ...[
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            '🔒 Saldo hanya dapat diubah melalui menu ISI/TARIK SALDO',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 25),

                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1ABC9C),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        onPressed: () async {
                          final navigator = Navigator.of(dialogContext);

                          String finalNamaRekening = isEdit
                              ? _namaCtrl.text
                              : (isLainnya
                                    ? _namaCtrl.text
                                    : selectedPredefined);

                          if (finalNamaRekening.trim().isEmpty) {
    if (!mounted) return;
                            NotificationHelper.showToast(context, 'Nama Rekening wajib diisi!', isError: true);
                            return;
                          }

                          String namaRekeningSimpan = finalNamaRekening
                              .trim()
                              .toUpperCase();

                          Map<String, dynamic> data = {
                            'kategori': kategoriForm,
                            'nama': namaRekeningSimpan,
                            'a.n': _pemilikCtrl.text.trim(),
                            'nomor': _nomorCtrl.text.trim(),
                            'waktu_update': FieldValue.serverTimestamp(),
                          };

                          if (kategoriForm == 'M-KIOS' &&
                              currentProvider.isNotEmpty &&
                              currentProvider != '-') {
                            data['provider'] = currentProvider;
                          }

                          // Jika tambah baru, cek apakah ada logo paten dari database template
                          if (!isEdit) {
                            String saldoStr = _saldoCtrl.text.replaceAll(
                              RegExp(r'[^0-9]'),
                              '',
                            );
                            data['saldo'] = saldoStr.isEmpty
                                ? 0
                                : int.parse(saldoStr);

                            if (!isLainnya) {
                              var matchItem = currentOptions.firstWhere(
                                (e) => e['nama'] == selectedPredefined,
                                orElse: () => <String, dynamic>{},
                              );
                              String finalLogoDb = (matchItem['logo'] ?? '')
                                  .toString();
                              if (finalLogoDb.isNotEmpty) {
                                data['logo'] = finalLogoDb; // Simpan logo paten
                              }
                            }
                          }

                          showDialog(
                            context: dialogContext,
                            barrierDismissible: false,
                            builder: (c) => const Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            ),
                          );

                          try {
                            if (!isEdit) {
                              await FirebaseFirestore.instance
                                  .collection('rekening')
                                  .add(data);
                            } else {
                              await FirebaseFirestore.instance
                                  .collection('rekening')
                                  .doc(doc.id)
                                  .set(data, SetOptions(merge: true));
                            }

                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext);
                            navigator.pop();
    if (!mounted) return;

                            NotificationHelper.showToast(context, 
                                  isEdit
                                      ? 'Informasi rekening diperbarui'
                                      : 'Rekening berhasil ditambahkan', isError: false);
                          } catch (e) {
                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext);
    if (!mounted) return;
                            NotificationHelper.showToast(context, 'Terjadi kesalahan: $e', isError: true);
                          }
                        },
                        child: Text(
                          isEdit ? 'SIMPAN PERUBAHAN' : 'TAMBAH REKENING',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildTextField(
    TextEditingController controller,
    String hint, {
    bool isNumber = false,
    bool isCurrency = false,
    TextCapitalization textCapitalization = TextCapitalization.none,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      textCapitalization: textCapitalization,
      inputFormatters: [
        if (isNumber) FilteringTextInputFormatter.digitsOnly,
        if (isCurrency) CurrencyInputFormatter(),
      ],
      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        prefixText: isCurrency ? 'Rp ' : null,
        prefixStyle: const TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.bold,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Container(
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
                      height: double.infinity,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFF8B3A62),
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  20,
                                  16,
                                  10,
                                ),
                                child: Stack(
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
                                    const Text(
                                      'MANAJEMEN\nREKENING',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: 1.2,
                                        shadows: [
                                          Shadow(
                                            color: Colors.black45,
                                            offset: Offset(1, 1),
                                            blurRadius: 2,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),

                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                child: Row(
                                  children: _categories.map((kategori) {
                                    bool isSelected =
                                        _selectedCategory == kategori;
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        right: 12.0,
                                      ),
                                      child: GestureDetector(
                                        onTap: () {
                                          setState(() {
                                            _selectedCategory = kategori;
                                          });
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF57253F),
                                            borderRadius: BorderRadius.circular(
                                              20,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.2,
                                                ),
                                                blurRadius: 4,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: Row(
                                            children: [
                                              if (isSelected) ...[
                                                const Icon(
                                                  Icons.arrow_drop_down,
                                                  color: Colors.blueGrey,
                                                  size: 18,
                                                ),
                                                const SizedBox(width: 4),
                                              ],
                                              Text(
                                                kategori,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                              const SizedBox(height: 24),

                              Expanded(
                                child: StreamBuilder<QuerySnapshot>(
                                  stream: FirebaseFirestore.instance
                                      .collection('rekening')
                                      .snapshots(),
                                  builder: (context, snapshot) {
                                    if (snapshot.connectionState ==
                                        ConnectionState.waiting) {
                                      return const Center(
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                        ),
                                      );
                                    }

                                    if (!snapshot.hasData ||
                                        snapshot.data!.docs.isEmpty) {
                                      return const Center(
                                        child: Text(
                                          'Belum ada data rekening.',
                                          style: TextStyle(color: Colors.white),
                                        ),
                                      );
                                    }

                                    var filteredDocs = snapshot.data!.docs
                                        .where((doc) {
                                          final data =
                                              doc.data()
                                                  as Map<String, dynamic>;
                                          String kategoriDb =
                                              data['kategori']
                                                  ?.toString()
                                                  .toUpperCase() ??
                                              '';
                                          return kategoriDb ==
                                              _selectedCategory;
                                        })
                                        .toList();

                                    if (filteredDocs.isEmpty) {
                                      return Center(
                                        child: Text(
                                          'Belum ada data $_selectedCategory.',
                                          style: const TextStyle(
                                            color: Colors.white70,
                                          ),
                                        ),
                                      );
                                    }

                                    return ListView.builder(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      itemCount: filteredDocs.length,
                                      itemBuilder: (context, index) {
                                        final doc = filteredDocs[index];
                                        return _buildRekeningCard(doc);
                                      },
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton(
        heroTag: 'btn_tambah_rekening',
        backgroundColor: const Color(0xFF1ABC9C),
        onPressed: () => _antiSpamTransition(context, () => _showFormDialog()),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
    );
  }

  Widget _buildRekeningCard(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    final namaBank = data['nama'] ?? 'Nama Bank';
    final pemilik = data['a.n'] ?? 'Nama Pemilik';
    final nomor = data['nomor'] ?? '-';
    final saldo = data['saldo'] ?? 0;
    final String kategoriDb = (data['kategori'] ?? '').toString().toUpperCase();

    // --- LOGIKA MENGAMBIL LOGO DARI DATABASE PADA KARTU REKENING ---
    String logoDb = (data['logo'] ?? '').toString();
    String logoPath = logoDb.isNotEmpty
        ? logoDb
        : '${namaBank.toLowerCase().replaceAll(" ", "")}_round.png';
    if (!logoPath.endsWith('.png') && !logoPath.endsWith('.jpg')) {
      logoPath += '.png';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: const Color(0xFF752F4E),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white, width: 3),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Image.asset(
                      'assets/logos/$logoPath',
                      width: 18,
                      height: 18,
                      errorBuilder: (context, error, stackTrace) => const Icon(
                        Icons.account_balance,
                        size: 18,
                        color: Colors.blue,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      namaBank,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              // --- PERBAIKAN: Tombol Hapus (Kiri) & Tombol Edit (Kanan) ---
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (kategoriDb !=
                      'CASH') // Sembunyikan tombol hapus jika CASH
                    IconButton(
                      padding: const EdgeInsets.only(right: 12),
                      constraints: const BoxConstraints(),
                      icon: const Icon(
                        Icons.delete,
                        color: Colors.redAccent,
                        size: 24,
                      ),
                      onPressed: () => _handleDeleteAccount(context, doc),
                    ),
                  IconButton(
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: const Icon(
                      Icons.edit_square,
                      color: Colors.white,
                      size: 24,
                    ),
                    onPressed: () => _antiSpamTransition(
                      context,
                      () => _showFormDialog(doc: doc),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            pemilik,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: Colors.black,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            nomor.toString(),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: const BoxDecoration(
                              color: Colors.amber,
                              shape: BoxShape.circle,
                            ),
                            child: const Text(
                              'Rp',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _formatRupiah(saldo),
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                                color: Colors.black,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    // --- FUNGSI PINTAR: TRANSFER SALDO ---
                    SizedBox(
                      width: double.infinity,
                      height: 26,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blueAccent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => _antiSpamTransition(
                          context,
                          () => _showTransferDialog(doc),
                        ),
                        child: const Text(
                          'TRANSFER',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // --- FUNGSI PINTAR: ISI SALDO ---
                    SizedBox(
                      width: double.infinity,
                      height: 26,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1ABC9C),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => _antiSpamTransition(
                          context,
                          () => _showIsiTarikSaldoDialog(doc, true),
                        ),
                        child: const Text(
                          'ISI SALDO',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    // --- FUNGSI PINTAR: TARIK SALDO ---
                    SizedBox(
                      width: double.infinity,
                      height: 26,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD81B60),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                          padding: EdgeInsets.zero,
                        ),
                        onPressed: () => _antiSpamTransition(
                          context,
                          () => _showIsiTarikSaldoDialog(doc, false),
                        ),
                        child: const Text(
                          'TARIK SALDO',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}








