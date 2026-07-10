import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/app_colors.dart';
import '../core/responsive_helper.dart';
import '../core/notification_helper.dart';

class ProfilTokoPage extends StatefulWidget {
  const ProfilTokoPage({super.key});

  @override
  State<ProfilTokoPage> createState() => _ProfilTokoPageState();
}

class _ProfilTokoPageState extends State<ProfilTokoPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final TextEditingController _namaCtrl = TextEditingController();
  final TextEditingController _alamatCtrl = TextEditingController();
  final TextEditingController _teleponCtrl = TextEditingController();
  final TextEditingController _pesanFooterCtrl = TextEditingController();

  @override
  void dispose() {
    _namaCtrl.dispose();
    _alamatCtrl.dispose();
    _teleponCtrl.dispose();
    _pesanFooterCtrl.dispose();
    super.dispose();
  }

  // =========================================================================
  // --- FUNGSI BANTUAN: ANTI-SPAM KLIK ---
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
    await Future.delayed(const Duration(milliseconds: 250));
    if (!ctx.mounted) return;
    Navigator.pop(ctx);
    action();
  }

  // =========================================================================
  // --- FORM EDIT PROFIL TOKO (DIUBAH MENJADI DIALOG RESPONSIVE) ---
  // =========================================================================
  void _showFormDialog(Map<String, dynamic> data, String docId) {
    _namaCtrl.text = data['nama'] ?? '';
    _alamatCtrl.text = data['alamat'] ?? '';
    _teleponCtrl.text = data['nomor_telepon'] ?? '';
    _pesanFooterCtrl.text = data['pesan_struk'] ?? '';

    // MENGGANTI BottomSheet MENJADI Dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          backgroundColor: const Color(0xFF752F4E),
          // --- KUNCI RESPONSIVE POPUP: Batasi lebar konten maksimal 400px ---
          child: SizedBox(
            width: 400,
            // --- KUNCI ANTI OVERFLOW: Tambahkan SingleChildScrollView ---
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'EDIT PROFIL TOKO',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 25),

                  // NAMA TOKO
                  const Text(
                    'Nama Toko',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _namaCtrl,
                    textCapitalization: TextCapitalization.words,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Contoh: Aplikasi Konter',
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
                  const SizedBox(height: 15),

                  // ALAMAT
                  const Text(
                    'Alamat Lengkap',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _alamatCtrl,
                    textCapitalization: TextCapitalization.words,
                    maxLines: 2,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Masukkan alamat toko...',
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
                  const SizedBox(height: 15),

                  // NOMOR TELEPON
                  const Text(
                    'Nomor Telepon / WhatsApp',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _teleponCtrl,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Contoh: 08123456789',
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
                  const SizedBox(height: 15),

                  // PESAN FOOTER STRUK
                  const Text(
                    'Pesan Struk (Bawah)',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _pesanFooterCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Contoh: Terima kasih telah berbelanja!',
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
                  const SizedBox(height: 30),

                  // --- PERBAIKAN TOMBOL SIMPAN & BATAL ---
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.white54),
                            padding: const EdgeInsets.symmetric(vertical: 14),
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
                            backgroundColor: const Color(0xFF1ABC9C),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(15),
                            ),
                          ),
                          onPressed: () async {
                            final navigator = Navigator.of(dialogContext);

                            if (_namaCtrl.text.trim().isEmpty) {
    if (!mounted) return;
                              NotificationHelper.showToast(context, 'Nama Toko wajib diisi!', isError: true);
                              return;
                            }

                            Map<String, dynamic> dataToSave = {
                              'nama': _namaCtrl.text.trim(),
                              'alamat': _alamatCtrl.text.trim(),
                              'nomor_telepon': _teleponCtrl.text.trim(),
                              'pesan_struk': _pesanFooterCtrl.text.trim(),
                              'waktu_update': FieldValue.serverTimestamp(),
                            };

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
                              if (docId.isNotEmpty) {
                                await _firestore
                                    .collection('profil_toko')
                                    .doc(docId)
                                    .set(dataToSave, SetOptions(merge: true));
                              } else {
                                // Jika database profil_toko masih benar-benar kosong, buat doc 'info_utama'
                                // Berikan logo default jika baru pertama kali dibuat
                                dataToSave['logo'] = 'logo_toko.png';
                                await _firestore
                                    .collection('profil_toko')
                                    .doc('info_utama')
                                    .set(dataToSave);
                              }

                              if (!dialogContext.mounted) return;
                              Navigator.pop(dialogContext); // tutup loading
                              navigator.pop(); // tutup modal
    if (!mounted) return;

                              NotificationHelper.showToast(context, 
                                    'Profil Toko berhasil diperbarui',
                                   isError: false);
                            } catch (e) {
                              if (!dialogContext.mounted) return;
                              Navigator.pop(dialogContext);
    if (!mounted) return;
                              NotificationHelper.showToast(context, 'Error: $e', isError: true);
                            }
                          },
                          child: const Text(
                            'SIMPAN PROFIL',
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
                                      'PROFIL TOKO',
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
                              const SizedBox(height: 20),

                              Expanded(
                                child: StreamBuilder<QuerySnapshot>(
                                  // Melimit ke 1 dokumen agar selalu mengambil profil yang pertama
                                  stream: _firestore
                                      .collection('profil_toko')
                                      .limit(1)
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

                                    var docs = snapshot.data?.docs ?? [];
                                    Map<String, dynamic> data = docs.isNotEmpty
                                        ? docs.first.data()
                                              as Map<String, dynamic>
                                        : {};
                                    String docId = docs.isNotEmpty
                                        ? docs.first.id
                                        : '';

                                    // Parsing data
                                    String namaToko =
                                        data['nama'] ?? 'Aplikasi Konter';
                                    String alamatToko =
                                        data['alamat'] ?? 'Alamat Belum Diatur';
                                    String telpToko =
                                        data['nomor_telepon'] ?? '-';
                                    String pesanStruk =
                                        data['pesan_struk'] ?? '-';

                                    // --- LOGIKA MENGAMBIL NAMA LOGO DARI DATABASE ---
                                    String logoDb = (data['logo'] ?? '')
                                        .toString();
                                    String logoPath = logoDb.isNotEmpty
                                        ? logoDb
                                        : 'logo_toko.png';

                                    // Pengecekan otomatis ekstensi .png
                                    if (!logoPath.endsWith('.png') &&
                                        !logoPath.endsWith('.jpg')) {
                                      logoPath += '.png';
                                    }

                                    return SingleChildScrollView(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 10,
                                      ),
                                      child: Column(
                                        children: [
                                          // --- BAGIAN LOGO & NAMA ---
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(20),
                                            decoration: BoxDecoration(
                                              color: Colors.white,
                                              borderRadius:
                                                  BorderRadius.circular(24),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(alpha: 0.1),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 5),
                                                ),
                                              ],
                                            ),
                                            child: Column(
                                              children: [
                                                // Ganti Icon Menjadi Logo Database dengan Fallback Icon Store
                                                CircleAvatar(
                                                  radius: 50,
                                                  backgroundColor:
                                                      Colors.grey.shade100,
                                                  child: ClipOval(
                                                    child: Image.asset(
                                                      'assets/logos/$logoPath',
                                                      width: 100,
                                                      height: 100,
                                                      fit: BoxFit
                                                          .cover, // Memastikan gambar membulat sempurna tanpa penyok
                                                      errorBuilder:
                                                          (
                                                            context,
                                                            error,
                                                            stackTrace,
                                                          ) {
                                                            // Jika file di assets/logos tidak ditemukan, munculkan ikon Store
                                                            return const Icon(
                                                              Icons.storefront,
                                                              size: 50,
                                                              color:
                                                                  Colors.grey,
                                                            );
                                                          },
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 16),
                                                Text(
                                                  namaToko,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    color: AppColors.textBlack,
                                                    fontSize: 22,
                                                    fontWeight: FontWeight.w900,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                                const SizedBox(height: 24),

                                                // --- RINCIAN DATA TOKO ---
                                                _buildInfoRow(
                                                  Icons.location_on,
                                                  'Alamat',
                                                  alamatToko,
                                                ),
                                                const Divider(
                                                  height: 24,
                                                  color: Colors.black12,
                                                ),
                                                _buildInfoRow(
                                                  Icons.phone,
                                                  'Nomor Telepon',
                                                  telpToko,
                                                ),
                                                const Divider(
                                                  height: 24,
                                                  color: Colors.black12,
                                                ),
                                                _buildInfoRow(
                                                  Icons.receipt_long,
                                                  'Pesan Struk',
                                                  pesanStruk,
                                                ),

                                                const SizedBox(height: 30),
                                                SizedBox(
                                                  width: double.infinity,
                                                  child: ElevatedButton.icon(
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor:
                                                          AppColors.primary,
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            vertical: 14,
                                                          ),
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              15,
                                                            ),
                                                      ),
                                                    ),
                                                    icon: const Icon(
                                                      Icons.edit,
                                                      color: Colors.white,
                                                    ),
                                                    label: const Text(
                                                      'EDIT PROFIL TOKO',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                        letterSpacing: 1,
                                                      ),
                                                    ),
                                                    onPressed: () =>
                                                        _antiSpamTransition(
                                                          context,
                                                          () => _showFormDialog(
                                                            data,
                                                            docId,
                                                          ),
                                                        ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 20),

                                          // --- PANDUAN PENGGUNAAN ---
                                          Container(
                                            width: double.infinity,
                                            padding: const EdgeInsets.all(16),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(
                                                alpha: 0.2,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                            child: const Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Icon(
                                                      Icons.info_outline,
                                                      color: Colors.white70,
                                                      size: 20,
                                                    ),
                                                    SizedBox(width: 8),
                                                    Text(
                                                      'Informasi',
                                                      style: TextStyle(
                                                        color: Colors.white,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                SizedBox(height: 8),
                                                Text(
                                                  'Data Profil Toko ini akan dicetak dan ditampilkan pada bagian atas setiap Struk (Resi) Pembayaran pelanggan Anda. Pastikan data yang dimasukkan sudah valid.',
                                                  style: TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 12,
                                                    height: 1.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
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
    );
  }

  Widget _buildInfoRow(IconData icon, String title, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.primary, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  color: Colors.black87,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}







