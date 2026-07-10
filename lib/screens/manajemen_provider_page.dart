import 'dart:async';
import 'package:flutter/material.dart';
import '../core/notification_helper.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/app_colors.dart';
import '../core/responsive_helper.dart';

class ManajemenProviderPage extends StatefulWidget {
  const ManajemenProviderPage({super.key});

  @override
  State<ManajemenProviderPage> createState() => _ManajemenProviderPageState();
}

class _ManajemenProviderPageState extends State<ManajemenProviderPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final TextEditingController _namaCtrl = TextEditingController();
  final TextEditingController _logoCtrl = TextEditingController();
  final TextEditingController _prefixCtrl = TextEditingController();

  @override
  void dispose() {
    _namaCtrl.dispose();
    _logoCtrl.dispose();
    _prefixCtrl.dispose();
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
    if (ctx.mounted) Navigator.pop(ctx); // Tutup loading
    action();
  }

  // =========================================================================
  // --- FUNGSI FORMAT NAMA FOTO OTOMATIS ---
  // =========================================================================
  String _formatLogoName(String name) {
    if (name.trim().isEmpty) return '';
    return '${name.trim().toLowerCase().replaceAll(' ', '')}.png';
  }

  // =========================================================================
  // --- DIALOG FORM TAMBAH / EDIT ---
  // =========================================================================
  void _showFormDialog({DocumentSnapshot? doc}) {
    bool isEdit = doc != null;
    if (isEdit) {
      _namaCtrl.text = doc['nama'] ?? '';
      _logoCtrl.text = doc['logo'] ?? '';

      // Menangani pembacaan data array (List) atau string dipisah koma
      var jn = doc['jenis_nomor'];
      List<String> prefixes = [];
      if (jn is List) {
        prefixes = jn.map((e) => e.toString().trim()).toList();
      } else if (jn is String) {
        prefixes = jn.split(',').map((e) => e.trim()).toList();
      }

      _prefixCtrl.text = prefixes.join(', ');
    } else {
      _namaCtrl.clear();
      _logoCtrl.clear();
      _prefixCtrl.clear();
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 16),
          child: StatefulBuilder(
            builder: (context, setStateBuilder) {
              return SingleChildScrollView(
                child: Container(
                  width: ResponsiveHelper.getMaxContentWidth(
                    MediaQuery.of(context).size.width,
                  ),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 15,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isEdit
                            ? 'Edit Prefix Provider'
                            : 'Tambah Provider Baru',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textBlack,
                        ),
                      ),
                      const SizedBox(height: 24),

                      // FIELD NAMA PROVIDER (OTOMATIS LOCK JIKA EDIT)
                      _buildTextField(
                        controller: _namaCtrl,
                        label: 'Nama Provider (Misal: Telkomsel)',
                        icon: Icons.business,
                        isReadOnly:
                            isEdit, // <--- KUNCI UTAMA: Menjadi Read-Only saat edit
                        onChanged: (val) {
                          if (!isEdit) {
                            setStateBuilder(() {
                              _logoCtrl.text = _formatLogoName(val);
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 16),

                      // FIELD LOGO (SELALU READ ONLY)
                      _buildTextField(
                        controller: _logoCtrl,
                        label: 'Nama File Logo (Otomatis)',
                        icon: Icons.image,
                        isReadOnly: true,
                      ),
                      const SizedBox(height: 16),

                      // FIELD PREFIX (SELALU BISA DIEDIT)
                      _buildTextField(
                        controller: _prefixCtrl,
                        label: 'Prefix / Nomor Depan (Pisahkan dengan koma)',
                        icon: Icons.numbers,
                        hint: '0812, 0813, 0852',
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 32),

                      // TOMBOL AKSI
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                side: const BorderSide(color: Colors.grey),
                              ),
                              child: const Text(
                                'Batal',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                if (_namaCtrl.text.trim().isEmpty) {
                                  NotificationHelper.showToast(context, 
                                        'Nama provider tidak boleh kosong!', isError: true);
                                  return;
                                }

                                // Merapikan penulisan prefix dari form input
                                List<String> prefixList = _prefixCtrl.text
                                    .split(',')
                                    .map((e) => e.trim())
                                    .where((e) => e.isNotEmpty)
                                    .toList();

                                Map<String, dynamic> data = {
                                  'nama': _namaCtrl.text.trim(),
                                  'logo': _logoCtrl.text.trim(),
                                  'jenis_nomor': prefixList,
                                  'waktu_update': FieldValue.serverTimestamp(),
                                };

                                try {
                                  if (isEdit) {
                                    await _firestore
                                        .collection('provider')
                                        .doc(doc.id)
                                        .update(data);
                                  } else {
                                    await _firestore
                                        .collection('provider')
                                        .add(data);
                                  }
                                  if (context.mounted) Navigator.pop(context);
                                } catch (e) {
                                  if (context.mounted) {
                                    NotificationHelper.showToast(context, 'Error: $e', isError: true);
                                  }
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF1ABC9C),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                elevation: 0,
                              ),
                              child: Text(
                                isEdit ? 'Simpan' : 'Tambah',
                                style: const TextStyle(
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
              );
            },
          ),
        );
      },
    );
  }

  // =========================================================================
  // --- WIDGET TEXTFIELD KUSTOM ---
  // =========================================================================
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool isReadOnly = false,
    String? hint,
    TextInputType? keyboardType,
    Function(String)? onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isReadOnly ? Colors.grey[200] : Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: TextField(
        controller: controller,
        readOnly: isReadOnly,
        keyboardType: keyboardType,
        onChanged: onChanged,
        style: TextStyle(
          color: isReadOnly ? Colors.grey[700] : AppColors.textBlack,
          fontWeight: isReadOnly ? FontWeight.bold : FontWeight.normal,
        ),
        decoration: InputDecoration(
          hintText: hint,
          labelText: label,
          labelStyle: TextStyle(color: Colors.grey[600], fontSize: 13),
          prefixIcon: Icon(icon, color: Colors.grey[500]),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 12,
          ),
        ),
      ),
    );
  }

  // =========================================================================
  // --- BUILD UI UTAMA ---
  // =========================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'MANAJEMEN PROVIDER',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w900,
            letterSpacing: 1.5,
            fontSize: 22,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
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
                                blurRadius: 15,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              // HEADER SECTION
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: const BoxDecoration(
                                  color: Color(0xFF6C2C4B),
                                  borderRadius: BorderRadius.only(
                                    topLeft: Radius.circular(24),
                                    topRight: Radius.circular(24),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.1,
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: const Icon(
                                        Icons.sim_card,
                                        color: Colors.white,
                                        size: 30,
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    const Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Daftar Provider',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 20,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            'Kelola data provider dan prefix nomor',
                                            style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 14,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // LIST DATA PROVIDER
                              Expanded(
                                child: StreamBuilder<QuerySnapshot>(
                                  stream: _firestore
                                      .collection('provider')
                                      .orderBy('nama')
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
                                      return _buildEmptyState();
                                    }

                                    final docs = snapshot.data!.docs;
                                    return ListView.separated(
                                      padding: const EdgeInsets.all(20),
                                      itemCount: docs.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 12),
                                      itemBuilder: (context, index) {
                                        var doc = docs[index];

                                        // Mengambil jenis_nomor yang bisa berupa list atau string
                                        var jn = doc['jenis_nomor'];
                                        List<String> prefixRaw = [];
                                        if (jn is List) {
                                          prefixRaw = jn
                                              .map((e) => e.toString().trim())
                                              .toList();
                                        } else if (jn is String) {
                                          prefixRaw = jn
                                              .split(',')
                                              .map((e) => e.trim())
                                              .toList();
                                        }
                                        String prefixText = prefixRaw.join(
                                          ', ',
                                        );

                                        // Parsing nama dan logo
                                        String pNama = doc['nama'] ?? '';
                                        String logoDb = (doc['logo'] ?? '')
                                            .toString();
                                        String logoPath = logoDb.isNotEmpty
                                            ? logoDb
                                            : '${pNama.toLowerCase().replaceAll(" ", "")}.png';

                                        if (!logoPath.endsWith('.png') &&
                                            !logoPath.endsWith('.jpg')) {
                                          logoPath += '.png';
                                        }

                                        return Container(
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(
                                                  alpha: 0.1,
                                                ),
                                                blurRadius: 5,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          child: ListTile(
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 20,
                                                  vertical: 8,
                                                ),
                                            leading: CircleAvatar(
                                              backgroundColor: Colors.grey[200],
                                              radius: 25,
                                              child: Image.asset(
                                                'assets/logos/$logoPath',
                                                width: 32,
                                                height: 32,
                                                errorBuilder: (c, e, s) =>
                                                    const Icon(
                                                      Icons.image,
                                                      color: Colors.grey,
                                                    ),
                                              ),
                                            ),
                                            title: Text(
                                              pNama,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 18,
                                                color: AppColors.textBlack,
                                              ),
                                            ),
                                            subtitle: Padding(
                                              padding: const EdgeInsets.only(
                                                top: 4.0,
                                              ),
                                              child: Text(
                                                'Prefix: $prefixText',
                                                style: TextStyle(
                                                  color: Colors.grey[700],
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            // HANYA TOMBOL EDIT (KARENA HAPUS SUDAH DIAKTIFKAN)
                                            trailing: IconButton(
                                              icon: const Icon(
                                                Icons.edit,
                                                color: Colors.blue,
                                              ),
                                              onPressed: () =>
                                                  _antiSpamTransition(
                                                    context,
                                                    () => _showFormDialog(
                                                      doc: doc,
                                                    ),
                                                  ),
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
        heroTag: 'btn_tambah_prov',
        backgroundColor: const Color(0xFF1ABC9C),
        onPressed: () => _antiSpamTransition(context, () => _showFormDialog()),
        child: const Icon(Icons.add, color: Colors.white, size: 30),
      ),
    );
  }

  // =========================================================================
  // --- WIDGET KETIKA DATA KOSONG ---
  // =========================================================================
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.sim_card_alert,
            size: 80,
            color: Colors.white.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          const Text(
            'Belum ada data Provider.',
            style: TextStyle(color: Colors.white70, fontSize: 16),
          ),
        ],
      ),
    );
  }
}


