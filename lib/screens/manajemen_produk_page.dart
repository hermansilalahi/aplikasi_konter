import 'dart:math';
import 'dart:ui' as ui;
import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import '../core/notification_helper.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:simple_barcode_scanner/simple_barcode_scanner.dart';

// --- IMPORT TAMBAHAN UNTUK CETAK WINDOWS ---
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../core/app_colors.dart';
import '../core/formatters.dart';
import '../core/responsive_helper.dart';
import '../widgets/custom_label.dart';
import '../widgets/custom_pill_toggle.dart';
import 'pengaturan_page.dart';

class ManajemenProdukPage extends StatefulWidget {
  const ManajemenProdukPage({super.key});

  @override
  State<ManajemenProdukPage> createState() => _ManajemenProdukPageState();
}

class _ManajemenProdukPageState extends State<ManajemenProdukPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final BlueThermalPrinter bluetooth = BlueThermalPrinter.instance;

  // --- CONTROLLER FORM ---
  final TextEditingController _namaCtrl = TextEditingController();
  final TextEditingController _kuotaCtrl = TextEditingController();
  final TextEditingController _hargaModalCtrl = TextEditingController();
  final TextEditingController _hargaJualCtrl = TextEditingController();
  final TextEditingController _stokCtrl = TextEditingController();
  final TextEditingController _barcodeCtrl = TextEditingController();

  // --- CONTROLLER SEARCH ---
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isSearching = false;
  String _searchQuery = '';

  String _kategoriProduk = 'Voucher';
  String _selectedProviderNama = '';
  String _selectedProviderLogo = '';

  String _selectedNamaVoucher = 'Voucher';
  final List<String> _namaVoucherList = ['Voucher', 'Kartu'];

  String _filterKategori = 'Semua';

  // --- STATE PROVIDER DINAMIS ---
  List<Map<String, dynamic>> dbProviderList = [];
  StreamSubscription<QuerySnapshot>? _providerSub;

  @override
  void initState() {
    super.initState();
    _listenProvider();
  }

  @override
  void dispose() {
    _providerSub?.cancel();
    _namaCtrl.dispose();
    _kuotaCtrl.dispose();
    _hargaModalCtrl.dispose();
    _hargaJualCtrl.dispose();
    _stokCtrl.dispose();
    _barcodeCtrl.dispose();
    _searchCtrl.dispose();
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
      if (mounted) {
        setState(() {
          dbProviderList = temp;
        });
      }
    });
  }

  String _generateRandomBarcodeStr(String kategori) {
    String randomCode = List.generate(
      8,
      (index) => Random().nextInt(10),
    ).join();
    String prefix = kategori == 'Voucher' ? 'VCH' : 'BRG';
    return '$prefix$randomCode';
  }

  Future<Uint8List?> _capturePng(GlobalKey key) async {
    try {
      RenderRepaintBoundary boundary =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint("Gagal capture gambar: $e");
      return null;
    }
  }

  // --- MENGAMBIL NAMA TOKO UNTUK LABEL ---
  Future<String> _getNamaToko() async {
    try {
      var snap = await FirebaseFirestore.instance
          .collection('profil_toko')
          .limit(1)
          .get();
      if (snap.docs.isNotEmpty) {
        return (snap.docs.first.data()['nama'] ?? 'APLIKASI KONTER')
            .toString()
            .toUpperCase();
      }
    } catch (e) {
      debugPrint('Error get nama toko: $e');
    }
    return 'APLIKASI KONTER';
  }

  // --- PERBAIKAN DOWNLOAD GAMBAR UNTUK WINDOWS & ANDROID ---
  Future<void> _downloadImage(GlobalKey key, String docId) async {
    Uint8List? pngBytes = await _capturePng(key);
    if (pngBytes == null) return;

    try {
      Directory? directory;

      if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
        // Ambil folder Downloads di PC
        directory = await getDownloadsDirectory();
      } else if (Platform.isAndroid) {
        // Folder Download di Android
        directory = Directory('/storage/emulated/0/Download');
        if (!await directory.exists()) {
          directory = await getExternalStorageDirectory();
        }
      } else {
        directory = await getApplicationDocumentsDirectory();
      }

      File imgFile = File('${directory!.path}/Label_Produk_$docId.png');
      await imgFile.writeAsBytes(pngBytes);
    if (!mounted) return;

      NotificationHelper.showToast(context, 'Gambar tersimpan di: ${imgFile.path}', isError: false);
    } catch (e) {
    if (!mounted) return;
      NotificationHelper.showToast(context, 'Gagal menyimpan gambar: $e', isError: true);
    }
  }

  Future<void> _shareImage(GlobalKey key, String docId) async {
    Uint8List? pngBytes = await _capturePng(key);
    if (pngBytes == null) return;

    try {
      final directory = await getTemporaryDirectory();
      final imgPath = await File('${directory.path}/Label_$docId.png').create();
      await imgPath.writeAsBytes(pngBytes);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(imgPath.path)],
          text: 'Label Barcode Produk - $docId',
        ),
      );
    } catch (e) {
    if (!mounted) return;
      NotificationHelper.showToast(context, 
            'Gagal membagikan gambar (Fitur Share mungkin tidak didukung di Windows)', isError: true);
    }
  }

  // --- PERBAIKAN CETAK UNTUK WINDOWS (PDF) & ANDROID (BLUETOOTH) ---
  Future<void> _prosesCetak(
    BuildContext dialogCtx,
    String namaToko,
    String namaProduk,
    String barcode,
    int hargaJual,
  ) async {
    if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      // PROSES CETAK KHUSUS WINDOWS (Menggunakan paket PDF & Printing)
      try {
        final pdf = pw.Document();

        // Menggunakan standar rasio kertas stiker thermal kecil (misal 50mm x 40mm)
        pdf.addPage(
          pw.Page(
            pageFormat: const PdfPageFormat(
              50 * PdfPageFormat.mm,
              40 * PdfPageFormat.mm,
              marginAll: 2 * PdfPageFormat.mm,
            ),
            build: (pw.Context ctx) {
              return pw.Center(
                child: pw.Column(
                  mainAxisSize: pw.MainAxisSize.min,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Text(
                      namaToko,
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                    ),
                    pw.SizedBox(height: 1),
                    pw.Text(
                      namaProduk,
                      style: const pw.TextStyle(fontSize: 7),
                      textAlign: pw.TextAlign.center,
                      maxLines: 2,
                    ),
                    pw.SizedBox(height: 2),
                    pw.BarcodeWidget(
                      data: barcode,
                      barcode: pw.Barcode.qrCode(),
                      width: 25 * PdfPageFormat.mm,
                      height: 25 * PdfPageFormat.mm,
                    ),
                    pw.SizedBox(height: 1),
                    pw.Text(
                      barcode,
                      style: pw.TextStyle(
                        fontSize: 6,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    pw.SizedBox(height: 1),
                    pw.Text(
                      AppFormatters.formatRupiah(hargaJual),
                      style: pw.TextStyle(
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 8,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );

        await Printing.layoutPdf(
          onLayout: (PdfPageFormat format) async => pdf.save(),
        );
        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
      } catch (e) {
    if (!mounted) return;
        NotificationHelper.showToast(context, 'Gagal memanggil fungsi cetak Windows: $e', isError: true);
      }
    } else {
      // PROSES CETAK KHUSUS ANDROID (Menggunakan Bluetooth Thermal)
      bool? isConnected = await bluetooth.isConnected;

      if (!mounted) return;

      if (isConnected == true) {
        bluetooth.printNewLine();
        bluetooth.printCustom(namaToko, 1, 1);
        bluetooth.printCustom(namaProduk, 0, 1);
        bluetooth.printQRcode(barcode, 150, 150, 1); // 1 = Center align
        bluetooth.printCustom(barcode, 0, 1);
        bluetooth.printCustom(AppFormatters.formatRupiah(hargaJual), 1, 1);
        bluetooth.printNewLine();
        bluetooth.printNewLine();
    if (!mounted) return;

        NotificationHelper.showToast(context, 'Mencetak Barcode...', isError: false);
        if (dialogCtx.mounted) Navigator.pop(dialogCtx);
      } else {
        showDialog(
          context: context,
          builder: (alertCtx) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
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
              'Printer Bluetooth belum terhubung. Silakan hubungkan terlebih dahulu di pengaturan aplikasi.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(alertCtx),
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
                ),
                onPressed: () {
                  Navigator.pop(alertCtx);
                  Navigator.pop(dialogCtx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const PengaturanPage(),
                    ),
                  );
                },
                child: const Text(
                  'Ke Pengaturan',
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
    }
  }

  // --- DESAIN LABEL BARCODE (DIPADATKAN) ---
  Widget _buildBarcodeVisual(String code) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        QrImageView(
          data: code,
          version: QrVersions.auto,
          size: 80.0, // Diperkecil agar hemat tempat stiker
          padding: EdgeInsets.zero, // Padding dihilangkan
          backgroundColor: Colors.white,
        ),
        const SizedBox(height: 2),
        Text(
          code,
          style: const TextStyle(
            fontSize: 9, // Font ID dikecilkan
            letterSpacing: 1.5,
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  // --- POPUP PREVIEW SEBELUM CETAK ---
  void _showPreviewDialog(String namaCetak, String docId, int hargaJual) {
    final GlobalKey previewKey = GlobalKey();

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return FutureBuilder<String>(
          future: _getNamaToko(),
          builder: (context, snapshot) {
            String namaTokoReal = snapshot.data ?? 'MEMUAT...';

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: SizedBox(
                width: 350,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.preview, color: AppColors.primary),
                          SizedBox(width: 8),
                          Text(
                            'Preview Cetak',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: AppColors.textBlack,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      RepaintBoundary(
                        key: previewKey,
                        child: Container(
                          width:
                              180, // Membatasi lebar agar terlihat seperti stiker
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(
                              color: Colors.black26,
                              width: 1,
                            ), // Border ditipiskan
                            borderRadius: BorderRadius.circular(8),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                namaTokoReal, // <--- NAMA TOKO DINAMIS
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Colors.black,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                namaCetak,
                                style: const TextStyle(
                                  fontSize: 10, // Diperkecil
                                  color: Colors.black87,
                                  fontWeight: FontWeight.w600,
                                ),
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4), // Jarak dipadatkan

                              _buildBarcodeVisual(docId),

                              const SizedBox(height: 4), // Jarak dipadatkan
                              Text(
                                AppFormatters.formatRupiah(hargaJual),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13, // Diperkecil tapi tetap tebal
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 25),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.download,
                              color: Colors.blueAccent,
                              size: 28,
                            ),
                            tooltip: 'Simpan ke Perangkat',
                            onPressed: () => _downloadImage(previewKey, docId),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.share,
                              color: Colors.green,
                              size: 28,
                            ),
                            tooltip: 'Bagikan',
                            onPressed: () => _shareImage(previewKey, docId),
                          ),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.button,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                            ),
                            icon: const Icon(
                              Icons.print,
                              color: Colors.white,
                              size: 20,
                            ),
                            label: const Text(
                              'Cetak',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            onPressed: () => _prosesCetak(
                              dialogCtx,
                              namaTokoReal,
                              namaCetak,
                              docId,
                              hargaJual,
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

  // --- FUNGSI EKSEKUSI HAPUS ---
  Future<void> _hapusProduk(BuildContext ctx, String id) async {
    await _firestore.collection('produk').doc(id).delete();

    if (!mounted) return;

    NotificationHelper.showToast(context, 'Produk berhasil dihapus', isError: false);
  }

  void _confirmDelete(BuildContext context, String docId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.redAccent),
            SizedBox(width: 8),
            Text(
              'Hapus Produk',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        content: const Text(
          'Apakah Anda yakin ingin menghapus produk ini secara permanen dari database?',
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
            onPressed: () {
              Navigator.pop(ctx);
              _hapusProduk(context, docId);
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

  // --- DIALOG FORM CRUD ---
  void _showFormDialog({DocumentSnapshot? doc}) {
    bool isEdit = doc != null;

    if (isEdit) {
      var data = doc.data() as Map<String, dynamic>;
      _kategoriProduk = data['kategori'] ?? 'Voucher';
      _stokCtrl.text = (data['stok'] ?? 0).toString();

      _hargaModalCtrl.text = AppFormatters.formatRupiahSingkat(
        data['harga_modal'] ?? 0,
      ).replaceAll('k', '000');

      _hargaJualCtrl.text = AppFormatters.formatRupiahSingkat(
        data['harga_jual'] ?? data['harga'] ?? 0,
      ).replaceAll('k', '000');

      if (_kategoriProduk == 'Voucher') {
        _selectedNamaVoucher = _namaVoucherList.contains(data['nama'])
            ? data['nama']
            : 'Voucher';
        _selectedProviderNama = data['provider'] ?? '';
        _selectedProviderLogo = data['logo'] ?? '';
        _kuotaCtrl.text = (data['kuota'] ?? '').replaceAll(' GB', '');
      } else {
        _namaCtrl.text = data['nama'] ?? '';
      }
      _barcodeCtrl.text = doc.id;
    } else {
      _kategoriProduk = 'Voucher';
      _selectedNamaVoucher = 'Voucher';
      _selectedProviderNama = '';
      _selectedProviderLogo = '';
      _namaCtrl.clear();
      _kuotaCtrl.clear();
      _hargaModalCtrl.clear();
      _hargaJualCtrl.clear();
      _stokCtrl.clear();
      _barcodeCtrl.clear();
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (BuildContext modalContext, StateSetter setStateModal) {
            return Dialog(
              backgroundColor: AppColors.card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isEdit ? 'EDIT PRODUK' : 'TAMBAH PRODUK BARU',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 20),

                      Row(
                        children: [
                          CustomPillToggle(
                            title: "VOUCHER",
                            isSelected: _kategoriProduk == 'Voucher',
                            onTap: () => setStateModal(
                              () => _kategoriProduk = 'Voucher',
                            ),
                          ),
                          const SizedBox(width: 12),
                          CustomPillToggle(
                            title: "BARANG",
                            isSelected: _kategoriProduk == 'Barang',
                            onTap: () =>
                                setStateModal(() => _kategoriProduk = 'Barang'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      if (_kategoriProduk == 'Voucher') ...[
                        const CustomLabel(text: 'Pilih Provider'),
                        if (dbProviderList.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Text(
                              'Belum ada data provider terdaftar.',
                              style: TextStyle(color: Colors.orangeAccent),
                            ),
                          )
                        else
                          Builder(
                            builder: (context) {
                              if (_selectedProviderNama.isEmpty ||
                                  !dbProviderList.any(
                                    (p) =>
                                        (p['nama'] ?? '') ==
                                        _selectedProviderNama,
                                  )) {
                                WidgetsBinding.instance.addPostFrameCallback((
                                  _,
                                ) {
                                  if (mounted) {
                                    setStateModal(() {
                                      var firstProv = dbProviderList.first;
                                      _selectedProviderNama =
                                          firstProv['nama'] ?? '';
                                      _selectedProviderLogo =
                                          firstProv['logo'] ?? '';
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
                                        dbProviderList.any(
                                          (p) =>
                                              p['nama'] ==
                                              _selectedProviderNama,
                                        )
                                        ? _selectedProviderNama
                                        : null,
                                    isExpanded: true,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.black,
                                    ),
                                    items: dbProviderList.map((prov) {
                                      String pNama = prov['nama'] ?? '';
                                      String pLogo = (prov['logo'] ?? '')
                                          .toString();

                                      if (pLogo.isNotEmpty &&
                                          !pLogo.endsWith('.png') &&
                                          !pLogo.endsWith('.jpg')) {
                                        pLogo += '.png';
                                      }
                                      if (pLogo.isEmpty && pNama.isNotEmpty) {
                                        pLogo =
                                            '${pNama.toLowerCase().replaceAll(" ", "")}.png';
                                      }

                                      return DropdownMenuItem(
                                        value: pNama,
                                        child: Row(
                                          children: [
                                            Image.asset(
                                              'assets/logos/$pLogo',
                                              width: 24,
                                              height: 24,
                                              errorBuilder: (c, e, s) =>
                                                  const Icon(
                                                    Icons.sim_card,
                                                    size: 24,
                                                    color: Colors.grey,
                                                  ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(pNama),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      setStateModal(() {
                                        _selectedProviderNama = val!;
                                        var match = dbProviderList.firstWhere(
                                          (p) => p['nama'] == val,
                                        );
                                        _selectedProviderLogo =
                                            match['logo'] ?? '';
                                      });
                                    },
                                  ),
                                ),
                              );
                            },
                          ),
                        const SizedBox(height: 15),

                        const CustomLabel(text: 'Pilih Nama Produk'),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _selectedNamaVoucher,
                              isExpanded: true,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                              items: _namaVoucherList
                                  .map(
                                    (e) => DropdownMenuItem(
                                      value: e,
                                      child: Text(e),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (val) => setStateModal(
                                () => _selectedNamaVoucher = val!,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 15),

                        const CustomLabel(text: 'Jumlah Kuota (Hanya Angka)'),
                        _buildTextField(
                          _kuotaCtrl,
                          'Contoh: 10',
                          isNumber: true,
                          suffixText: 'GB',
                        ),
                        const SizedBox(height: 15),
                      ] else ...[
                        const CustomLabel(text: 'Nama Barang'),
                        _buildTextField(
                          _namaCtrl,
                          'Contoh: Casing HP...',
                          textCapitalization: TextCapitalization.words,
                        ),
                        const SizedBox(height: 15),
                      ],

                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const CustomLabel(text: 'Harga Modal (Rp)'),
                                _buildTextField(
                                  _hargaModalCtrl,
                                  '0',
                                  isNumber: true,
                                  isCurrency: true,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 15),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const CustomLabel(text: 'Harga Jual (Rp)'),
                                _buildTextField(
                                  _hargaJualCtrl,
                                  '0',
                                  isNumber: true,
                                  isCurrency: true,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 15),

                      const CustomLabel(text: 'Jumlah Stok'),
                      _buildTextField(_stokCtrl, '0', isNumber: true),
                      const SizedBox(height: 15),

                      const CustomLabel(text: 'Barcode Produk (Opsional / Bawaan)'),
                      _buildTextField(
                        _barcodeCtrl,
                        'Scan / Ketik. Kosongkan utk auto-generate',
                        readOnly: isEdit,
                        suffixIcon: (Platform.isAndroid || Platform.isIOS) && !isEdit
                            ? IconButton(
                                icon: const Icon(Icons.qr_code_scanner, color: AppColors.primary),
                                onPressed: () async {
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
                                  if (res != null && res != '-1' && res.isNotEmpty) {
                                    setStateModal(() {
                                      _barcodeCtrl.text = res;
                                    });
                                  }
                                },
                              )
                            : null,
                      ),

                      const SizedBox(height: 30),

                      // TOMBOL SIMPAN & BATAL
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(color: Colors.white54),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              onPressed: () => Navigator.pop(dialogContext),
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
                                backgroundColor: AppColors.button,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              onPressed: () async {
                                final navigator = Navigator.of(dialogContext);

                                bool isVoucher = _kategoriProduk == 'Voucher';

                                if ((!isVoucher && _namaCtrl.text.isEmpty) ||
                                    _hargaModalCtrl.text.isEmpty ||
                                    _hargaJualCtrl.text.isEmpty ||
                                    _stokCtrl.text.isEmpty ||
                                    (isVoucher && _kuotaCtrl.text.isEmpty)) {
    if (!mounted) return;
                                  NotificationHelper.showToast(context, 
                                        'Harap lengkapi semua data wajib!', isError: true);
                                  return;
                                }

                                String customBarcode = _barcodeCtrl.text.trim();
                                String docId = isEdit
                                    ? doc.id
                                    : (customBarcode.isNotEmpty 
                                        ? customBarcode 
                                        : _generateRandomBarcodeStr(_kategoriProduk));

                                String hargaModalStr = _hargaModalCtrl.text
                                    .replaceAll(RegExp(r'[^0-9]'), '');
                                String hargaJualStr = _hargaJualCtrl.text
                                    .replaceAll(RegExp(r'[^0-9]'), '');
                                String stokStr = _stokCtrl.text.replaceAll(
                                  RegExp(r'[^0-9]'),
                                  '',
                                );

                                Map<String, dynamic> data = {
                                  'kategori': _kategoriProduk,
                                  'nama': isVoucher
                                      ? _selectedNamaVoucher
                                      : _namaCtrl.text.trim(),
                                  'harga_modal': hargaModalStr.isEmpty
                                      ? 0
                                      : int.parse(hargaModalStr),
                                  'harga_jual': hargaJualStr.isEmpty
                                      ? 0
                                      : int.parse(hargaJualStr),
                                  'stok': stokStr.isEmpty
                                      ? 0
                                      : int.parse(stokStr),
                                  'waktu_update': FieldValue.serverTimestamp(),
                                };

                                if (isVoucher) {
                                  data['provider'] = _selectedProviderNama;
                                  data['logo'] = _selectedProviderLogo;
                                  data['kuota'] =
                                      '${_kuotaCtrl.text.trim()} GB';
                                }

                                await _firestore
                                    .collection('produk')
                                    .doc(docId)
                                    .set(data, SetOptions(merge: true));

                                navigator.pop();
    if (!mounted) return;
                                NotificationHelper.showToast(context, 
                                      isEdit
                                          ? 'Produk diperbarui'
                                          : 'Produk ditambahkan', isError: false);
                              },
                              child: Text(
                                isEdit ? 'SIMPAN PERUBAHAN' : 'BUAT & SIMPAN',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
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

  Widget _buildTextField(
    TextEditingController controller,
    String hint, {
    bool isNumber = false,
    bool isCurrency = false,
    TextCapitalization textCapitalization = TextCapitalization.none,
    String? suffixText,
    bool readOnly = false,
    Widget? suffixIcon,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      textCapitalization: textCapitalization,
      inputFormatters: [
        if (isNumber) FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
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
        suffixText: suffixText,
        suffixStyle: const TextStyle(
          color: Colors.black,
          fontWeight: FontWeight.bold,
        ),
        suffixIcon: suffixIcon,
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
      backgroundColor: AppColors.maroon,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: SizedBox(
                width: ResponsiveHelper.getMaxContentWidth(
                  constraints.maxWidth,
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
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
                          if (_isSearching)
                            Container(
                              margin: const EdgeInsets.only(
                                left: 45,
                                right: 45,
                              ),
                              height: 40,
                              child: TextField(
                                controller: _searchCtrl,
                                autofocus: true,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Cari Produk / Barcode...',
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
                                onChanged: (val) {
                                  setState(() {
                                    _searchQuery = val.toLowerCase();
                                  });
                                },
                              ),
                            )
                          else
                            const Column(
                              children: [
                                Text(
                                  'MANAJEMEN',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    letterSpacing: 1,
                                  ),
                                ),
                                Text(
                                  'PRODUK',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ],
                            ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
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
                                  }
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.3),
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
                            dropdownColor: AppColors.maroon,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                            items: ['Semua', 'Voucher', 'Barang'].map((e) {
                              return DropdownMenuItem(
                                value: e,
                                child: Center(
                                  child: Text(
                                    e == 'Semua' ? 'Semua Produk' : e,
                                  ),
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setState(() => _filterKategori = val!);
                            },
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    Expanded(
                      child: StreamBuilder<QuerySnapshot>(
                        stream: _firestore
                            .collection('produk')
                            .orderBy('waktu_update', descending: true)
                            .snapshots(),
                        builder: (streamCtx, snapshot) {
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
                                'Belum ada data produk.',
                                style: TextStyle(color: Colors.white70),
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
                              String prov = (data['provider'] ?? '')
                                  .toLowerCase();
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
                                style: TextStyle(color: Colors.white70),
                              ),
                            );
                          }

                          return GridView.builder(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: 1.15,
                                ),
                            itemCount: filteredDocs.length,
                            itemBuilder: (gridCtx, index) {
                              var doc = filteredDocs[index];
                              var data = doc.data() as Map<String, dynamic>;

                              bool isVoucher = data['kategori'] == 'Voucher';
                              String providerName = (data['provider'] ?? '')
                                  .toString();
                              String logoImg = (data['logo'] ?? '').toString();

                              int hModal = data['harga_modal'] ?? 0;
                              int hJual =
                                  data['harga_jual'] ?? data['harga'] ?? 0;
                              int stok = data['stok'] ?? 0;

                              if (isVoucher && providerName.isNotEmpty) {
                                var matchProv = dbProviderList.where((p) {
                                  return (p['nama'] ?? '')
                                          .toString()
                                          .toUpperCase() ==
                                      providerName.toUpperCase();
                                }).firstOrNull;

                                if (matchProv != null &&
                                    (matchProv['logo'] ?? '')
                                        .toString()
                                        .isNotEmpty) {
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
                                  ? '$namaProduk $providerName'
                                        .trim()
                                        .toUpperCase()
                                  : namaProduk.toUpperCase();

                              if (titleLine1.isEmpty) {
                                titleLine1 = 'BARANG';
                              }

                              String titleLine2 = isVoucher
                                  ? (data['kuota'] ?? '').toString()
                                  : '';

                              return Card(
                                clipBehavior: Clip.antiAlias,
                                color: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                                elevation: 4,
                                child: Stack(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.all(10),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.spaceBetween,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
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
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        fontSize: 12,
                                                      ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                    ),
                                                    if (titleLine2.isNotEmpty)
                                                      Text(
                                                        titleLine2,
                                                        style: const TextStyle(
                                                          color: Colors.black54,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 11,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              CircleAvatar(
                                                radius: 22,
                                                backgroundColor:
                                                    Colors.grey.shade200,
                                                child: logoImg.isNotEmpty
                                                    ? Image.asset(
                                                        'assets/logos/$logoImg',
                                                        width: 32,
                                                        height: 32,
                                                        errorBuilder:
                                                            (c, e, s) =>
                                                                const Icon(
                                                                  Icons.image,
                                                                  size: 20,
                                                                  color: Colors
                                                                      .grey,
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
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    mainAxisAlignment:
                                                        MainAxisAlignment
                                                            .center,
                                                    children: [
                                                      Text(
                                                        'Modal: ${AppFormatters.formatRupiah(hModal)}',
                                                        style: const TextStyle(
                                                          color: Colors.black54,
                                                          fontSize: 10,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Text(
                                                        'Jual: ${AppFormatters.formatRupiah(hJual)}',
                                                        style: const TextStyle(
                                                          color:
                                                              Colors.redAccent,
                                                          fontSize: 11,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                      const SizedBox(height: 6),

                                                      Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .center,
                                                        children: [
                                                          Text(
                                                            'Stok: $stok',
                                                            style: TextStyle(
                                                              color: stok <= 0
                                                                  ? Colors.red
                                                                  : Colors
                                                                        .black,
                                                              fontSize: 14,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w900,
                                                            ),
                                                          ),
                                                          if (stok > 0 &&
                                                              stok < 2) ...[
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            const Icon(
                                                              Icons.lightbulb,
                                                              color:
                                                                  Colors.amber,
                                                              size: 14,
                                                            ),
                                                            const Text(
                                                              'Menipis',
                                                              style: TextStyle(
                                                                color: Colors
                                                                    .amber,
                                                                fontSize: 10,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    InkWell(
                                                      onTap: () =>
                                                          _showFormDialog(
                                                            doc: doc,
                                                          ),
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              4,
                                                            ),
                                                        decoration:
                                                            const BoxDecoration(
                                                              color:
                                                                  Colors.black,
                                                              shape: BoxShape
                                                                  .circle,
                                                            ),
                                                        child: const Icon(
                                                          Icons.edit,
                                                          color: Colors.white,
                                                          size: 12,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 5),
                                                    InkWell(
                                                      onTap: () =>
                                                          _confirmDelete(
                                                            context,
                                                            doc.id,
                                                          ),
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              4,
                                                            ),
                                                        decoration:
                                                            const BoxDecoration(
                                                              color: Colors
                                                                  .redAccent,
                                                              shape: BoxShape
                                                                  .circle,
                                                            ),
                                                        child: const Icon(
                                                          Icons.delete,
                                                          color: Colors.white,
                                                          size: 12,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 5),
                                                    InkWell(
                                                      onTap: () {
                                                        String namaCetak =
                                                            isVoucher
                                                            ? '${data['nama']} ${data['provider']} ${data['kuota']}'
                                                            : data['nama'];
                                                        _showPreviewDialog(
                                                          namaCetak,
                                                          doc.id,
                                                          hJual,
                                                        );
                                                      },
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              4,
                                                            ),
                                                        decoration:
                                                            const BoxDecoration(
                                                              color: Colors
                                                                  .blueAccent,
                                                              shape: BoxShape
                                                                  .circle,
                                                            ),
                                                        child: const Icon(
                                                          Icons.print,
                                                          color: Colors.white,
                                                          size: 12,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),

                                          const SizedBox(height: 6),
                                          Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                Icons.barcode_reader,
                                                size: 14,
                                                color: Colors.grey[600],
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  "ID: ${doc.id}",
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.grey[800],
                                                    letterSpacing: 1,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),

                                    if (stok <= 0)
                                      Positioned.fill(
                                        child: Container(
                                          color: Colors.red.withValues(
                                            alpha: 0.55,
                                          ),
                                          child: Center(
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 12,
                                                        vertical: 6,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          8,
                                                        ),
                                                    boxShadow: [
                                                      BoxShadow(
                                                        color: Colors.black
                                                            .withValues(
                                                              alpha: 0.3,
                                                            ),
                                                        blurRadius: 4,
                                                      ),
                                                    ],
                                                  ),
                                                  child: const Text(
                                                    'STOK HABIS',
                                                    style: TextStyle(
                                                      color: Colors.red,
                                                      fontWeight:
                                                          FontWeight.w900,
                                                      fontSize: 14,
                                                      letterSpacing: 1,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 12),
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    InkWell(
                                                      onTap: () =>
                                                          _showFormDialog(
                                                            doc: doc,
                                                          ),
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              6,
                                                            ),
                                                        decoration:
                                                            BoxDecoration(
                                                              color:
                                                                  Colors.black,
                                                              shape: BoxShape
                                                                  .circle,
                                                              border: Border.all(
                                                                color: Colors
                                                                    .white,
                                                                width: 2,
                                                              ),
                                                            ),
                                                        child: const Icon(
                                                          Icons.edit,
                                                          color: Colors.white,
                                                          size: 16,
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(width: 12),
                                                    InkWell(
                                                      onTap: () =>
                                                          _confirmDelete(
                                                            context,
                                                            doc.id,
                                                          ),
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              6,
                                                            ),
                                                        decoration:
                                                            BoxDecoration(
                                                              color: Colors
                                                                  .redAccent,
                                                              shape: BoxShape
                                                                  .circle,
                                                              border: Border.all(
                                                                color: Colors
                                                                    .white,
                                                                width: 2,
                                                              ),
                                                            ),
                                                        child: const Icon(
                                                          Icons.delete,
                                                          color: Colors.white,
                                                          size: 16,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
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
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.success,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'PRODUK BARU',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        onPressed: () => _showFormDialog(),
      ),
    );
  }
}







