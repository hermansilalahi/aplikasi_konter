import 'package:flutter/material.dart';
import '../core/notification_helper.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../core/app_colors.dart';
import '../core/responsive_helper.dart';
import 'manajemen_rekening_page.dart';
import 'manajemen_produk_page.dart';
import 'laporan_keuangan_page.dart';
import 'manajemen_provider_page.dart';
import 'profil_toko_page.dart';

class ManagementPage extends StatefulWidget {
  const ManagementPage({super.key});

  @override
  State<ManagementPage> createState() => _ManagementPageState();
}

class _ManagementPageState extends State<ManagementPage> {
  // Mengambil data user yang sedang login dari Authentication
  final User? currentUser = FirebaseAuth.instance.currentUser;

  // Daftar menu untuk halaman Management
  final List<Map<String, dynamic>> _managementMenus = [
    {
      'icon': Icons.account_balance,
      'title': 'Manajemen Rekening',
      'subtitle': 'Tambah, edit, atau hapus data saldo bank & e-wallet',
    },
    {
      'icon': Icons.people,
      'title': 'Manajemen Karyawan',
      'subtitle': 'Kelola akses dan data kasir',
    },
    {
      'icon': Icons.category,
      'title': 'Kategori & Produk',
      'subtitle': 'Atur harga modal dan harga jual',
    },
    {
      'icon': Icons.analytics,
      'title': 'Laporan Keuangan',
      'subtitle': 'Rekapitulasi laba rugi dan arus kas',
    },
    {
      'icon': Icons.sim_card,
      'title': 'Manajemen Provider',
      'subtitle': 'Atur daftar provider pulsa dan paket data',
    },
    {
      'icon': Icons.storefront,
      'title': 'Profil Toko',
      'subtitle': 'Atur nama toko, alamat, dan informasi struk',
    },
  ];

  // =========================================================================
  // --- FUNGSI POPUP BERHASIL & GAGAL ---
  // =========================================================================
  void _showSuccessPopup() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 60),
            const SizedBox(height: 16),
            const Text(
              'Berhasil',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            const SizedBox(height: 8),
            const Text(
              'Profil Anda berhasil diperbarui.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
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
      ),
    );
  }

  void _showErrorPopup(String errorMessage) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error, color: Colors.redAccent, size: 60),
            const SizedBox(height: 16),
            const Text(
              'Edit Gagal',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20),
            ),
            const SizedBox(height: 8),
            Text(
              errorMessage,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
            const SizedBox(height: 20),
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
      ),
    );
  }

  // =========================================================================
  // --- FORM EDIT PROFIL USER (NAMA & EMAIL) ---
  // =========================================================================
  void _showEditProfileDialog(String currentName, String currentEmail) {
    final TextEditingController namaCtrl = TextEditingController(
      text: currentName,
    );
    final TextEditingController emailCtrl = TextEditingController(
      text: currentEmail,
    );
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Row(
                children: [
                  Icon(Icons.edit_note, color: AppColors.primary),
                  SizedBox(width: 8),
                  Text(
                    'Edit Profil',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: namaCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Nama Lengkap',
                      prefixIcon: const Icon(Icons.person),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    readOnly: true,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      prefixIcon: const Icon(Icons.email),
                      filled: true,
                      fillColor: Colors.grey.shade200,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '* Email dan Foto Profil hanya dapat diubah oleh sistem utama.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.redAccent,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
              actions: [
                if (isLoading)
                  const Padding(
                    padding: EdgeInsets.only(right: 16.0),
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                else ...[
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
                    ),
                    onPressed: () async {
                      if (namaCtrl.text.trim().isEmpty) {
                        return;
                      }

                      setStateDialog(() => isLoading = true);

                      try {
                        // 1. Update Firestore (Nama)
                        if (currentUser != null) {
                          await FirebaseFirestore.instance
                              .collection('user')
                              .doc(currentUser!.uid)
                              .update({'nama': namaCtrl.text.trim()});
                        }

                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext); // Tutup dialog form

                        // Refresh UI untuk merefleksikan perubahan
                        setState(() {});

                        // Jika berhasil, munculkan popup berhasil biasa
                        _showSuccessPopup();
                      } catch (e) {
                        setStateDialog(() => isLoading = false);
                        Navigator.pop(dialogContext); // Tutup form
                        _showErrorPopup(e.toString());
                      }
                    },
                    child: const Text(
                      'Simpan',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  // =========================================================================
  // --- WIDGET HEADER PROFIL USER ---
  // =========================================================================
  Widget _buildProfileHeader() {
    if (currentUser == null) return const SizedBox();

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('user')
          .doc(currentUser!.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          );
        }

        var userData = snapshot.data?.data() as Map<String, dynamic>? ?? {};
        String nama = userData['nama'] ?? 'Pengguna';
        String foto = userData['foto'] ?? '';

        // Email diambil langsung dari Firebase Authentication
        String email = currentUser!.email ?? 'Email tidak tersedia';

        // Logika Gambar Profil
        Widget avatarWidget;
        if (foto.isNotEmpty && foto.startsWith('http')) {
          avatarWidget = CircleAvatar(
            radius: 32,
            backgroundImage: NetworkImage(foto),
            backgroundColor: Colors.white24,
          );
        } else {
          avatarWidget = const CircleAvatar(
            radius: 32,
            backgroundColor: Colors.white24,
            child: Icon(Icons.person, size: 36, color: Colors.white),
          );
        }

        return Container(
          margin: const EdgeInsets.fromLTRB(20, 20, 20, 10),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFF752F4E),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white24, width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              avatarWidget,
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        email,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.edit, color: Colors.white),
                tooltip: 'Edit Profil',
                onPressed: () => _showEditProfileDialog(nama, email),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.maroon,
        title: const Text(
          'Management Toko',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.3),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/textures/pink_textured_bg.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: SizedBox(
                width: ResponsiveHelper.getMaxContentWidth(
                  constraints.maxWidth,
                ),
                height: double.infinity,
                child: Column(
                  children: [
                    // --- WIDGET HEADER PROFIL ---
                    _buildProfileHeader(),

                    // --- DAFTAR MENU ---
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                        itemCount: _managementMenus.length,
                        itemBuilder: (listContext, index) {
                          final menu = _managementMenus[index];
                          return Card(
                            elevation: 3,
                            margin: const EdgeInsets.only(bottom: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () async {
                                showDialog(
                                  context: listContext,
                                  barrierDismissible: false,
                                  builder: (BuildContext c) {
                                    return const Center(
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                      ),
                                    );
                                  },
                                );

                                await Future.delayed(
                                  const Duration(milliseconds: 250),
                                );

                                if (!listContext.mounted) return;
                                Navigator.pop(listContext);

                                // --- NAVIGASI MENU ---
                                if (menu['title'] == 'Manajemen Rekening') {
                                  Navigator.push(
                                    listContext,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const ManajemenRekeningPage(),
                                    ),
                                  );
                                } else if (menu['title'] ==
                                    'Kategori & Produk') {
                                  Navigator.push(
                                    listContext,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const ManajemenProdukPage(),
                                    ),
                                  );
                                } else if (menu['title'] ==
                                    'Laporan Keuangan') {
                                  Navigator.push(
                                    listContext,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const LaporanKeuanganPage(),
                                    ),
                                  );
                                } else if (menu['title'] ==
                                    'Manajemen Provider') {
                                  Navigator.push(
                                    listContext,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const ManajemenProviderPage(),
                                    ),
                                  );
                                } else if (menu['title'] == 'Profil Toko') {
                                  Navigator.push(
                                    listContext,
                                    MaterialPageRoute(
                                      builder: (context) =>
                                          const ProfilTokoPage(),
                                    ),
                                  );
                                } else {
                                  NotificationHelper.showToast(
                                    listContext,
                                    'Menu ${menu['title']} sedang dikembangkan.',
                                    isError: false,
                                  );
                                }
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                child: ListTile(
                                  leading: Container(
                                    width: 50,
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: AppColors.maroon.withValues(
                                        alpha: 0.1,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      menu['icon'],
                                      color: AppColors.maroon,
                                      size: 28,
                                    ),
                                  ),
                                  title: Text(
                                    menu['title'],
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: AppColors.textBlack,
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      menu['subtitle'],
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.arrow_forward_ios,
                                    size: 16,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                            ),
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
    );
  }
}
