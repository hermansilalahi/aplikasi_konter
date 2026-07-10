import 'dart:async';
import 'dart:io'; // Tambahan untuk mendeteksi OS (Windows/Android)
import 'package:flutter/material.dart';
import 'core/notification_helper.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:window_manager/window_manager.dart'; // Tambahan plugin window manager

import 'package:toastification/toastification.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/app_colors.dart';
import 'core/formatters.dart';
import 'core/responsive_helper.dart';
import 'services/network_service.dart';
import 'screens/management_page.dart';
import 'screens/tarik_tunai_page.dart';
import 'screens/setor_tunai_page.dart';
import 'screens/pembayaran_page.dart';
import 'screens/pulsa_paket_page.dart';
import 'screens/riwayat_transaksi_page.dart';
import 'screens/pengaturan_page.dart';
import 'screens/struk_dialog.dart';
import 'screens/beli_page.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // =========================================================================
  // --- 1. MENGAMBIL NAMA TOKO DARI DATABASE UNTUK JUDUL AWAL APLIKASI ---
  // =========================================================================
  String appTitle =
      'Aplikasi Kasir Konter Konter'; // Nama default jika gagal/kosong
  try {
    var snapshot = await FirebaseFirestore.instance
        .collection('profil_toko')
        .limit(1)
        .get();
    if (snapshot.docs.isNotEmpty) {
      var data = snapshot.docs.first.data();
      if (data['nama'] != null && data['nama'].toString().isNotEmpty) {
        appTitle = data['nama'].toString().trim().toUpperCase();
      }
    }
  } catch (e) {
    debugPrint('Gagal mengambil nama toko awal: $e');
  }

  // =========================================================================
  // --- 2. KONFIGURASI KHUSUS DESKTOP (WINDOWS/MAC/LINUX) ---
  // =========================================================================
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();

    WindowOptions windowOptions = WindowOptions(
      size: const Size(1280, 720), // Ukuran awal saat aplikasi baru dibuka
      minimumSize: const Size(
        900,
        650,
      ), // Batas paling kecil layar bisa ditarik
      center: true, // Otomatis muncul di tengah monitor
      backgroundColor: Colors.transparent,
      skipTaskbar: false,
      titleBarStyle: TitleBarStyle.normal,
      title: appTitle, // <--- JUDUL WINDOWS DINAMIS DARI DATABASE
    );

    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  // Melempar nama aplikasi awal ke widget KasirApp
  runApp(KasirApp(initialTitle: appTitle));
}

class KasirApp extends StatelessWidget {
  final String initialTitle;
  const KasirApp({super.key, required this.initialTitle});

  @override
  Widget build(BuildContext context) {
    return ToastificationWrapper(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: initialTitle, // <--- NAMA PROSES APLIKASI DINAMIS DARI DATABASE
        theme: ThemeData(
          scaffoldBackgroundColor: AppColors.background,
          colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
          fontFamily: 'Roboto',
        ),
        home: const DashboardScreen(),
      ),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // --- STATE DETEKSI INTERNET ---
  bool _isConnected = true;
  late StreamSubscription _connectivitySubscription;

  // --- MENU DATA LIST ---
  final List<Map<String, dynamic>> _menuDataList = [
    {'icon': Icons.account_balance_wallet, 'title': 'Tarik Tunai'},
    {'icon': Icons.publish, 'title': 'Setor Tunai'},
    {'icon': Icons.receipt_long, 'title': 'Pembayaran'},
    {'icon': Icons.phone_android, 'title': 'Pulsa/Paket'},
    {'icon': Icons.shopping_cart, 'title': 'Beli'},
    {'icon': Icons.data_usage, 'title': 'Management'},
    {'icon': Icons.history, 'title': 'Riwayat'},
    {'icon': Icons.settings, 'title': 'Pengaturan'},
  ];

  @override
  void initState() {
    super.initState();
    _initConnectivity(); // Mulai sensor internet saat aplikasi dibuka
  }

  @override
  void dispose() {
    _connectivitySubscription.cancel(); // Matikan sensor jika halaman ditutup
    super.dispose();
  }

  // --- FUNGSI SENSOR INTERNET TERUS-MENERUS ---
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

  // ===========================================================================
  // --- FUNGSI CEK AKSES MANAGEMENT (FINGERPRINT / PASSWORD) ---
  // ===========================================================================
  Future<void> _checkManagementAccess(BuildContext context) async {
    bool isMobile = !kIsWeb && (Platform.isAndroid || Platform.isIOS);

    if (isMobile) {
      final prefs = await SharedPreferences.getInstance();
      bool isFingerprintEnabled = prefs.getBool('fingerprint_enabled') ?? false;

      if (isFingerprintEnabled) {
        final LocalAuthentication auth = LocalAuthentication();
        bool canAuthenticateWithBiometrics = await auth.canCheckBiometrics;
        bool canAuthenticate = canAuthenticateWithBiometrics || await auth.isDeviceSupported();

        if (canAuthenticate) {
          try {
            final bool didAuthenticate = await auth.authenticate(
              localizedReason: 'Silakan pindai sidik jari Anda untuk mengakses Manajemen',
              persistAcrossBackgrounding: true,
              biometricOnly: false,
            );

            if (!context.mounted) return;

            if (didAuthenticate) {
              NotificationHelper.showToast(context, 'Akses Sidik Jari Berhasil', isError: false);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ManagementPage()),
              );
              return; // Sukses, jangan lanjut ke _showLoginDialog
            }
          } catch (e) {
            debugPrint('Error Fingerprint: $e');
            // Lanjut ke fallback jika terjadi error
          }
        }
      }
    }

    // Fallback ke _showLoginDialog
    if (!context.mounted) return;
    _showLoginDialog(context);
  }

  // ===========================================================================
  // --- FUNGSI POPUP LOGIN (KHUSUS MANAGEMENT) ---
  // ===========================================================================
  void _showLoginDialog(BuildContext context) {
    final TextEditingController emailCtrl = TextEditingController();
    final TextEditingController passwordCtrl = TextEditingController();
    bool isObscure = true;
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (contextStateful, setStateDialog) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              contentPadding: const EdgeInsets.all(24),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.admin_panel_settings,
                        size: 60,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Akses Manajemen',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textBlack,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Silakan masukkan email dan password owner untuk melanjutkan.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 24),

                      // INPUT EMAIL
                      TextFormField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Email',
                          prefixIcon: const Icon(
                            Icons.email,
                            color: AppColors.primary,
                          ),
                          filled: true,
                          fillColor: Colors.grey.shade100,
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
                      const SizedBox(height: 12),

                      // INPUT PASSWORD
                      TextFormField(
                        controller: passwordCtrl,
                        obscureText: isObscure,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Password',
                          prefixIcon: const Icon(
                            Icons.lock,
                            color: AppColors.primary,
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              isObscure
                                  ? Icons.visibility_off
                                  : Icons.visibility,
                              color: Colors.grey,
                            ),
                            onPressed: () {
                              setStateDialog(() {
                                isObscure = !isObscure;
                              });
                            },
                          ),
                          filled: true,
                          fillColor: Colors.grey.shade100,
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

                      // TOMBOL LUPA PASSWORD
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () {
                            Navigator.pop(dialogContext); // Tutup popup login
                            _showResetPasswordDialog(
                              context,
                            ); // Buka popup reset
                          },
                          child: const Text(
                            'Lupa Password?',
                            style: TextStyle(
                              color: Colors.blueAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // TOMBOL LOGIN & BATAL
                      isLoading
                          ? const CircularProgressIndicator(
                              color: AppColors.primary,
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: TextButton(
                                    onPressed: () =>
                                        Navigator.pop(dialogContext),
                                    child: const Text(
                                      'Batal',
                                      style: TextStyle(
                                        color: Colors.grey,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 2,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.success,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                    ),
                                    onPressed: () async {
                                      String inputEmail = emailCtrl.text.trim();
                                      String inputPass = passwordCtrl.text
                                          .trim();

                                      if (inputEmail.isEmpty ||
                                          inputPass.isEmpty) {
                                        NotificationHelper.showToast(context, 'Email dan Password wajib diisi!', isError: true);
                                        return;
                                      }

                                      setStateDialog(() => isLoading = true);

                                      try {
                                        UserCredential userCredential =
                                            await FirebaseAuth.instance
                                                .signInWithEmailAndPassword(
                                                  email: inputEmail,
                                                  password: inputPass,
                                                );

                                        String uid = userCredential.user!.uid;
                                        DocumentSnapshot userDoc =
                                            await _firestore
                                                .collection('user')
                                                .doc(uid)
                                                .get();

                                        if (!dialogContext.mounted) return;

                                        if (userDoc.exists) {
                                          var userData =
                                              userDoc.data()
                                                  as Map<String, dynamic>;
                                          String namaUser =
                                              userData['nama'] ?? 'Admin';

                                          Navigator.pop(dialogContext);
                                          if (!context.mounted) return;

                                          NotificationHelper.showToast(context, 'Selamat datang, $namaUser!', isError: false);

                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  const ManagementPage(),
                                            ),
                                          );
                                        } else {
                                          await FirebaseAuth.instance.signOut();
                                          setStateDialog(
                                            () => isLoading = false,
                                          );
                                          if (!context.mounted) return;

                                          NotificationHelper.showToast(context, 'Akses Ditolak: Data profil Anda tidak ditemukan di database.', isError: true);
                                        }
                                      } on FirebaseAuthException catch (e) {
                                        setStateDialog(() => isLoading = false);
                                        String pesanError =
                                            'Terjadi kesalahan saat login.';
                                        if (e.code == 'user-not-found' ||
                                            e.code == 'invalid-email') {
                                          pesanError =
                                              'Email belum terdaftar atau salah format.';
                                        } else if (e.code == 'wrong-password' ||
                                            e.code == 'invalid-credential') {
                                          pesanError =
                                              'Password yang Anda masukkan salah.';
                                        } else if (e.code ==
                                            'too-many-requests') {
                                          pesanError =
                                              'Terlalu banyak percobaan gagal. Coba lagi nanti.';
                                        }

                                        if (!context.mounted) return;
                                        NotificationHelper.showToast(context, pesanError, isError: true);
                                      } catch (e) {
                                        setStateDialog(() => isLoading = false);
                                        if (!context.mounted) return;
                                        NotificationHelper.showToast(context, 'Terjadi kesalahan sistem: $e', isError: true);
                                      }
                                    },
                                    child: const Text(
                                      'MASUK',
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

  // ===========================================================================
  // --- FUNGSI POPUP RESET PASSWORD (KIRIM LINK KE EMAIL) ---
  // ===========================================================================
  void _showResetPasswordDialog(BuildContext context) {
    final TextEditingController emailResetCtrl = TextEditingController();
    bool isResetting = false;

    showDialog(
      context: context,
      builder: (BuildContext resetContext) {
        return StatefulBuilder(
          builder: (contextStateful, setStateReset) {
            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              contentPadding: const EdgeInsets.all(24),
              content: SizedBox(
                width: 400,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.mark_email_read,
                        size: 60,
                        color: Colors.blueAccent,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Reset Password',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textBlack,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Masukkan email toko Anda. Kami akan mengirimkan tautan untuk mengatur ulang password Anda.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 24),

                      // INPUT EMAIL RESET
                      TextFormField(
                        controller: emailResetCtrl,
                        keyboardType: TextInputType.emailAddress,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Masukkan Email Anda',
                          prefixIcon: const Icon(
                            Icons.email,
                            color: Colors.blueAccent,
                          ),
                          filled: true,
                          fillColor: Colors.grey.shade100,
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
                      const SizedBox(height: 24),

                      isResetting
                          ? const CircularProgressIndicator(
                              color: Colors.blueAccent,
                            )
                          : Row(
                              children: [
                                Expanded(
                                  child: TextButton(
                                    onPressed: () {
                                      Navigator.pop(resetContext);
                                      _showLoginDialog(
                                        context,
                                      ); // Kembali ke form login
                                    },
                                    child: const Text(
                                      'Batal',
                                      style: TextStyle(
                                        color: Colors.grey,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 2,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: Colors.blueAccent,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(15),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                    ),
                                    onPressed: () async {
                                      String emailToReset = emailResetCtrl.text
                                          .trim();
                                      if (emailToReset.isEmpty ||
                                          !emailToReset.contains('@')) {
                                        NotificationHelper.showToast(context, 'Format email tidak valid!', isError: true);
                                        return;
                                      }

                                      setStateReset(() => isResetting = true);

                                      try {
                                        await FirebaseAuth.instance
                                            .sendPasswordResetEmail(
                                              email: emailToReset,
                                            );

                                        if (!resetContext.mounted) return;
                                        Navigator.pop(
                                          resetContext,
                                        ); // Tutup form reset
                                        if (!context.mounted) return;

                                        NotificationHelper.showToast(context, 'Link reset password berhasil dikirim ke email Anda. Silakan cek Inbox/Spam.', isError: false);
                                      } catch (e) {
                                        setStateReset(
                                          () => isResetting = false,
                                        );
                                        if (!context.mounted) return;

                                        NotificationHelper.showToast(context, 'Gagal mengirim email: Email mungkin belum didaftarkan pada sistem.', isError: true);
                                      }
                                    },
                                    child: const Text(
                                      'KIRIM LINK',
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

  // ===========================================================================
  // --- BUILDER UTAMA (RESPONSIVE DENGAN LAYOUT BUILDER) ---
  // ===========================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          // 1. BACKGROUND FULL SCREEN
          Container(
            width: double.infinity,
            height: double.infinity,
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/textures/pink_textured_bg.png'),
                fit: BoxFit.cover,
              ),
            ),
          ),

          // 2. KONTEN UTAMA APLIKASI
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                bool isDesktop =
                    constraints.maxWidth >= ResponsiveHelper.tabletMaxWidth;

                return Center(
                  child: SizedBox(
                    width: ResponsiveHelper.getMaxContentWidth(
                      constraints.maxWidth,
                    ),
                    height: double.infinity,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 30,
                      ),
                      child: Column(
                        children: [
                          // --- HEADER NAMA TOKO DINAMIS DARI DATABASE ---
                          StreamBuilder<QuerySnapshot>(
                            stream: _firestore
                                .collection('profil_toko')
                                .limit(1)
                                .snapshots(),
                            builder: (context, snapshot) {
                              String namaToko =
                                  'Aplikasi Kasir Konter'; // Default awal

                              if (snapshot.hasData &&
                                  snapshot.data!.docs.isNotEmpty) {
                                var data =
                                    snapshot.data!.docs.first.data()
                                        as Map<String, dynamic>;
                                namaToko =
                                    (data['nama'] ?? 'Aplikasi Kasir Konter')
                                        .toString()
                                        .trim()
                                        .toUpperCase();

                                // ======================================================
                                // --- 3. UPDATE JUDUL WINDOWS SECARA REALTIME ---
                                // Jika nama toko diedit di halaman Profil Toko, judul Windows langsung berubah!
                                // ======================================================
                                if (Platform.isWindows ||
                                    Platform.isMacOS ||
                                    Platform.isLinux) {
                                  windowManager.setTitle(namaToko);
                                }
                              }

                              // Logika pemisah kata agar desain 2 warna tetap jalan
                              List<String> words = namaToko.split(' ');
                              String kataPertama = words.isNotEmpty
                                  ? words[0]
                                  : '';
                              String kataSisa = words.length > 1
                                  ? '\n${words.sublist(1).join(' ')}'
                                  : '';

                              return Center(
                                child: RichText(
                                  textAlign: TextAlign.center,
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: kataPertama,
                                        style: const TextStyle(
                                          color: Colors.orange,
                                          fontSize: 32,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 1.5,
                                        ),
                                      ),
                                      TextSpan(
                                        text: kataSisa,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 32,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 1.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 25),

                          // WADAH TOTAL SALDO
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: AppColors.maroon,
                              borderRadius: BorderRadius.circular(20),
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
                                const Text(
                                  'TOTAL SALDO',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1,
                                  ),
                                ),
                                const SizedBox(height: 20),

                                StreamBuilder<QuerySnapshot>(
                                  stream: _firestore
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
                                      return const Text(
                                        'Belum ada data saldo',
                                        style: TextStyle(color: Colors.white70),
                                      );
                                    }

                                    final rekeningDocs = snapshot.data!.docs;

                                    return GridView.builder(
                                      gridDelegate:
                                          SliverGridDelegateWithFixedCrossAxisCount(
                                            crossAxisCount: isDesktop ? 3 : 2,
                                            crossAxisSpacing: 14,
                                            mainAxisSpacing: 14,
                                            childAspectRatio: isDesktop
                                                ? 3.5
                                                : 2.9,
                                          ),
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      itemCount: rekeningDocs.length,
                                      itemBuilder: (context, index) {
                                        var data =
                                            rekeningDocs[index].data()
                                                as Map<String, dynamic>;
                                        String namaRekening =
                                            data['nama'] ??
                                            rekeningDocs[index].id;
                                        int saldo = data['saldo'] ?? 0;

                                        String namaFileLogo =
                                            data['logo'] ??
                                            '${namaRekening.toLowerCase().replaceAll(' ', '')}_round.png';

                                        String logoPath =
                                            'assets/logos/$namaFileLogo';

                                        return _buildDynamicSaldoItem(
                                          namaRekening,
                                          saldo,
                                          logoPath,
                                        );
                                      },
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 35),

                          // GRID TOMBOL MENU UTAMA
                          GridView.builder(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 4,
                                  crossAxisSpacing: isDesktop ? 24 : 16,
                                  mainAxisSpacing: isDesktop ? 24 : 20,
                                  childAspectRatio: isDesktop ? 1.1 : 0.82,
                                ),
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _menuDataList.length,
                            itemBuilder: (context, index) {
                              return _buildMenuButton(
                                _menuDataList[index]['icon']!,
                                _menuDataList[index]['title']!,
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // --- OVERLAY BLOKIR JIKA TIDAK ADA INTERNET ---
          if (!_isConnected)
            Container(
              width: double.infinity,
              height: double.infinity,
              color: Colors.black.withValues(alpha: 0.85),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.wifi_off, color: Colors.redAccent, size: 80),
                  const SizedBox(height: 20),
                  const Text(
                    'TIDAK ADA INTERNET',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 2,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 40),
                    child: Text(
                      'Untuk mencegah kesalahan data, seluruh fitur aplikasi terkunci sementara hingga koneksi internet kembali normal.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 40),
                  CircularProgressIndicator(
                    color: Colors.white.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 15),
                  const Text(
                    'Menunggu koneksi terhubung...',
                    style: TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDynamicSaldoItem(
    String namaRekening,
    int saldo,
    String logoPath,
  ) {
    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Image.asset(
              logoPath,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.account_balance_wallet,
                color: Colors.grey,
                size: 16,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              AppFormatters.formatRupiah(saldo),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 14,
                color: AppColors.textBlack,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMenuButton(IconData iconData, String title) {
    return GestureDetector(
      onTap: () async {
        if (!_isConnected) return;

        if (title == 'Management') {
          _checkManagementAccess(context);
          return;
        }

        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext c) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.white),
            );
          },
        );

        await Future.delayed(const Duration(milliseconds: 250));

        if (!mounted) return;
        Navigator.pop(context);

        if (title == 'Tarik Tunai') {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const TarikTunaiPage()),
          );
          if (!mounted) return;
          if (result != null && result['status'] == 'success') {
            showReceiptPopup(
              context,
              result['amount'],
              result['account'],
              result['detail_pengirim'] ?? '-',
              jenisTransaksi: 'Tarik Tunai',
              sisaSaldo: result['sisa_saldo'],
              saldoCash: result['cashier_saldo'],
              idTransaksi: result['id_transaksi'],
            );
          }
        } else if (title == 'Setor Tunai') {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const SetorTunaiPage()),
          );
          if (!mounted) return;
          if (result != null && result['status'] == 'success') {
            showReceiptPopup(
              context,
              result['amount'],
              result['account'],
              result['detail_transaksi'] ?? '-',
              jenisTransaksi: 'Setor Tunai',
              sisaSaldo: result['sisa_saldo'],
              saldoCash: result['cashier_saldo'],
              idTransaksi: result['id_transaksi'],
            );
          }
        } else if (title == 'Pulsa/Paket') {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const PulsaPaketPage()),
          );
          if (!mounted) return;
          if (result != null && result['status'] == 'success') {
            showReceiptPopup(
              context,
              result['amount'],
              result['account'],
              result['detail_transaksi'] ?? '-',
              jenisTransaksi: result['jenis'],
              sisaSaldo: result['sisa_saldo'],
              saldoCash: result['cashier_saldo'],
              idTransaksi: result['id_transaksi'],
              providerName: result['provider'],
            );
          }
        } else if (title == 'Pembayaran') {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const PembayaranPage()),
          );
          if (!mounted) return;
          if (result != null && result['status'] == 'success') {
            showReceiptPopup(
              context,
              result['amount'],
              result['account'],
              result['detail_transaksi'] ?? '-',
              jenisTransaksi: result['jenis'],
              sisaSaldo: result['sisa_saldo'],
              saldoCash: result['cashier_saldo'],
              idTransaksi: result['id_transaksi'],
            );
          }
        } else if (title == 'Beli') {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const BeliPage()),
          );
        } else if (title == 'Pengaturan') {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const PengaturanPage()),
          );
        } else if (title == 'Riwayat') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const RiwayatTransaksiPage(),
            ),
          );
        } else {
          NotificationHelper.showToast(context, 'Menu $title belum dibuat.', isError: false);
        }
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
              color: AppColors.maroon,
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.2),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(child: Icon(iconData, color: Colors.white, size: 32)),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}



