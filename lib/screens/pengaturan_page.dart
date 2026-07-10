import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:local_auth/local_auth.dart';
import '../core/notification_helper.dart';
import 'package:blue_thermal_printer/blue_thermal_printer.dart';
import 'package:app_settings/app_settings.dart';
import '../core/app_colors.dart';
import '../core/responsive_helper.dart';
import '../widgets/custom_label.dart';

class PengaturanPage extends StatefulWidget {
  const PengaturanPage({super.key});

  @override
  State<PengaturanPage> createState() => _PengaturanPageState();
}

class _PengaturanPageState extends State<PengaturanPage> {
  // --- STATE PRINTER BLUETOOTH ---
  BlueThermalPrinter bluetooth = BlueThermalPrinter.instance;
  List<BluetoothDevice> _devices = [];
  BluetoothDevice? _selectedDevice;
  bool _connected = false;
  bool _isBluetoothOn = false;
  StreamSubscription<int?>? _bluetoothStateSubscription;
  Timer? _deviceRefreshTimer;

  // --- STATE PENGATURAN UMUM ---
  bool _isSoundActive = true;
  bool _isDarkMode = false;
  String _selectedLanguage = 'Indonesia';
  final List<String> _languages = ['Indonesia', 'English (UK)'];

  // --- STATE KEAMANAN ---
  bool _isFingerprintEnabled = false;

  @override
  void initState() {
    super.initState();
    _initBluetooth();
    _loadPreferences();

    // Listener untuk mendeteksi perubahan Bluetooth secara real-time
    _bluetoothStateSubscription = bluetooth.onStateChanged().listen((state) {
      if (!mounted) {
        return;
      }
      if (state == BlueThermalPrinter.STATE_ON) {
        setState(() => _isBluetoothOn = true);
        _refreshDevices();
      } else if (state == BlueThermalPrinter.STATE_OFF) {
        setState(() {
          _isBluetoothOn = false;
          _connected = false;
        });
      } else if (state == BlueThermalPrinter.CONNECTED) {
        setState(() => _connected = true);
      } else if (state == BlueThermalPrinter.DISCONNECTED) {
        setState(() => _connected = false);
      }
    });

    _deviceRefreshTimer = Timer.periodic(const Duration(seconds: 3), (timer) {
      if (_isBluetoothOn && mounted) {
        _refreshDevices();
      }
    });
  }

  @override
  void dispose() {
    _bluetoothStateSubscription?.cancel();
    _deviceRefreshTimer?.cancel();
    super.dispose();
  }

  // ==========================================
  // FUNGSI BLUETOOTH PRINTER
  // ==========================================
  Future<void> _initBluetooth() async {
    bool? isOn = await bluetooth.isOn;
    bool? isConnected = await bluetooth.isConnected;

    if (!mounted) return;

    setState(() {
      _isBluetoothOn = isOn ?? false;
      _connected = isConnected ?? false;
    });

    if (isOn == true) {
      _refreshDevices();
    }
  }

  Future<void> _refreshDevices() async {
    try {
      List<BluetoothDevice> devices = await bluetooth.getBondedDevices();

      // FILTER PINTAR V3: Blacklist Murni (Sangat Aman)
      devices = devices.where((device) {
        String name = (device.name ?? '').toLowerCase();

        // Memblokir perangkat yang PASTI BUKAN printer (Mobil, Headset, TV, dll)
        bool isBlacklisted =
            name.contains('car') ||
            name.contains('audio') ||
            name.contains('headset') ||
            name.contains('speaker') ||
            name.contains('tws') ||
            name.contains('watch') ||
            name.contains('tv') ||
            name.contains('earbuds') ||
            name.contains('buds') ||
            name.contains('airpods') ||
            name.contains('macbook') ||
            name.contains('iphone');

        // Loloskan semua perangkat selain yang ada di daftar hitam di atas
        return !isBlacklisted;
      }).toList();

      if (mounted) {
        setState(() {
          _devices = devices;
          // Validasi agar pilihan sebelumnya tetap ada jika terdeteksi
          if (_selectedDevice != null) {
            try {
              _selectedDevice = _devices.firstWhere(
                (d) => d.address == _selectedDevice!.address,
              );
            } catch (e) {
              _selectedDevice = null;
            }
          }
        });
      }
    } catch (e) {
      debugPrint("Error refresh devices: $e");
    }
  }

  // --- LOGIKA LOAD & TOGGLE FINGERPRINT ---
  Future<void> _loadPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() {
        _isFingerprintEnabled = prefs.getBool('fingerprint_enabled') ?? false;
      });
    }
  }

  void _toggleFingerprint(bool value) {
    // Ubah UI sementara untuk responsivitas
    setState(() => _isFingerprintEnabled = value);

    if (value) {
      // Mengaktifkan fingerprint: Minta verifikasi password dulu
      _showVerificationDialog(
        isActivating: true,
        onSuccess: () async {
          // Setelah login sukses, lakukan cek biometrik
          final LocalAuthentication auth = LocalAuthentication();
          bool canCheckBiometrics = await auth.canCheckBiometrics;
          bool isDeviceSupported = await auth.isDeviceSupported();

          if (!canCheckBiometrics || !isDeviceSupported) {
            if (!mounted) return;
            _showBiometricNotSupportedDialog();
            setState(() => _isFingerprintEnabled = false);
            return;
          }

          try {
            final bool didAuthenticate = await auth.authenticate(
              localizedReason: 'Pindai sidik jari Anda untuk mengaktifkan fitur keamanan ini',
              persistAcrossBackgrounding: true,
              biometricOnly: false,
            );

            if (didAuthenticate) {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setBool('fingerprint_enabled', true);
              if (mounted) {
                setState(() => _isFingerprintEnabled = true);
                NotificationHelper.showToast(context, 'Login Fingerprint diaktifkan!', isError: false);
              }
            } else {
              // Gagal / Cancel fingerprint scan
              if (mounted) {
                setState(() => _isFingerprintEnabled = false);
                NotificationHelper.showToast(context, 'Otentikasi dibatalkan', isError: true);
              }
            }
          } catch (e) {
            if (!mounted) return;
            setState(() => _isFingerprintEnabled = false);
            _showBiometricNotSupportedDialog();
          }
        },
      );
    } else {
      // Mematikan fingerprint: Minta verifikasi password
      _showVerificationDialog(
        isActivating: false,
        onSuccess: () async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('fingerprint_enabled', false);
          setState(() => _isFingerprintEnabled = false);
          if (!mounted) return;
          NotificationHelper.showToast(context, 'Fingerprint berhasil dinonaktifkan', isError: false);
        },
      );
    }
  }

  void _showBiometricNotSupportedDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.fingerprint, color: AppColors.error, size: 60),
            const SizedBox(height: 16),
            const Text(
              'Fingerprint Tidak Aktif',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 8),
            const Text(
              'Perangkat Anda belum mengaktifkan atau tidak mendeteksi sidik jari. Silakan aktifkan fitur keamanan (Fingerprint/Face Unlock) di pengaturan HP Anda terlebih dahulu.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Batal', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                  ),
                ),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      AppSettings.openAppSettings(type: AppSettingsType.security);
                    },
                    child: const Text('Ke Pengaturan', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showVerificationDialog({required bool isActivating, required Function() onSuccess}) {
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              contentPadding: const EdgeInsets.all(24),
              content: SizedBox(
                width: 350,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.security, size: 50, color: isActivating ? AppColors.primary : AppColors.error),
                    const SizedBox(height: 16),
                    const Text(
                      'Verifikasi Keamanan',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isActivating 
                          ? 'Masukkan email dan password untuk mengaktifkan Fingerprint.'
                          : 'Masukkan email dan password untuk menonaktifkan Fingerprint.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: emailCtrl,
                      decoration: InputDecoration(
                        hintText: 'Email',
                        prefixIcon: const Icon(Icons.email, color: AppColors.primary),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: passwordCtrl,
                      obscureText: isObscure,
                      decoration: InputDecoration(
                        hintText: 'Password',
                        prefixIcon: const Icon(Icons.lock, color: AppColors.primary),
                        suffixIcon: IconButton(
                          icon: Icon(isObscure ? Icons.visibility_off : Icons.visibility),
                          onPressed: () {
                            setStateDialog(() => isObscure = !isObscure);
                          },
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    isLoading
                        ? const CircularProgressIndicator(color: AppColors.primary)
                        : Row(
                            children: [
                              Expanded(
                                child: TextButton(
                                  onPressed: () {
                                    Navigator.pop(dialogContext);
                                    // Kembalikan UI toggle ke keadaan sebelumnya jika dibatalkan
                                    setState(() {
                                      _isFingerprintEnabled = !isActivating;
                                    });
                                  },
                                  child: const Text('Batal', style: TextStyle(color: Colors.grey)),
                                ),
                              ),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isActivating ? AppColors.primary : AppColors.error,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: () async {
                                    String email = emailCtrl.text.trim();
                                    String pass = passwordCtrl.text.trim();
                                    if (email.isEmpty || pass.isEmpty) {
                                      NotificationHelper.showToast(context, 'Email/Password wajib diisi', isError: true);
                                      return;
                                    }
                                    setStateDialog(() => isLoading = true);
                                    try {
                                      await FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: pass);
                                      if (!mounted || !dialogContext.mounted) return;
                                      Navigator.pop(dialogContext);
                                      onSuccess(); // panggil aksi sukses
                                    } catch (e) {
                                      setStateDialog(() => isLoading = false);
                                      if (!mounted) return;
                                      NotificationHelper.showToast(context, 'Verifikasi gagal. Cek kembali akun Anda.', isError: true);
                                    }
                                  },
                                  child: Text(isActivating ? 'Verifikasi' : 'Nonaktifkan', style: const TextStyle(color: Colors.white)),
                                ),
                              ),
                            ],
                          ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // FUNGSI BANTUAN UNTUK POPUP LOADING
  void _showLoadingDialog(String message, Color iconColor) {
    showDialog(
      context: context,
      barrierDismissible: false, // Tidak bisa ditutup dengan mengetuk luar area
      builder: (BuildContext ctx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
          content: Row(
            children: [
              CircularProgressIndicator(color: iconColor),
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

  Future<void> _connect() async {
    if (_selectedDevice == null) {
      NotificationHelper.showToast(
        context,
        'Pilih perangkat terlebih dahulu!',
        isError: true,
      );
      return;
    }

    // Tampilkan Popup Loading Hubungkan
    _showLoadingDialog('Menghubungkan ke printer...', AppColors.success);

    try {
      await bluetooth.connect(_selectedDevice!);

      if (!mounted) return;
      Navigator.pop(context); // Tutup Popup Loading

      setState(() => _connected = true);
      NotificationHelper.showToast(
        context,
        'Printer Berhasil Terhubung!',
        isError: false,
      );
    } catch (error) {
      if (!mounted) return;
      Navigator.pop(context); // Tutup Popup Loading

      setState(() => _connected = false);
      NotificationHelper.showToast(
        context,
        'Gagal Menghubungkan Printer. Pastikan printer menyala.',
        isError: true,
      );
    }
  }

  Future<void> _disconnect() async {
    // Tampilkan Popup Loading Putuskan
    _showLoadingDialog('Memutuskan koneksi printer...', AppColors.error);

    try {
      await bluetooth.disconnect();

      if (!mounted) return;
      Navigator.pop(context); // Tutup Popup Loading

      setState(() => _connected = false);
      NotificationHelper.showToast(
        context,
        'Printer Berhasil Diputuskan.',
        isError: false,
      );
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context); // Tutup Popup Loading
      debugPrint("Error disconnect: $e");
    }
  }

  Future<void> _testPrint() async {
    bool? isConnected = await bluetooth.isConnected;

    if (!mounted) return;

    if (isConnected == true) {
      bluetooth.printNewLine();
      bluetooth.printCustom("HERMAN SILALAHI", 3, 1);
      bluetooth.printNewLine();
      bluetooth.printCustom("Web Developer - 082273355284", 1, 1);
      bluetooth.printNewLine();
      bluetooth.printNewLine();

      try {
        bluetooth.paperCut();
      } catch (e) {
        debugPrint("Printer tidak support potong kertas otomatis");
      }

      NotificationHelper.showToast(
        context,
        'Mencetak struk test...',
        isError: false,
      );
    } else {
      NotificationHelper.showToast(
        context,
        'Printer tidak terhubung.',
        isError: true,
      );
    }
  }

  // ==========================================
  // WIDGET BANTUAN UNTUK MENU PENGATURAN
  // ==========================================
  Widget _buildSwitchTile(
    String title,
    IconData icon,
    bool value,
    Function(bool) onChanged,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white24),
      ),
      child: ListTile(
        leading: Icon(icon, color: Colors.white),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        trailing: Switch(
          value: value,
          onChanged: onChanged,
          activeThumbColor: AppColors.success,
          activeTrackColor: AppColors.success.withValues(alpha: 0.4),
          inactiveThumbColor: Colors.grey,
          inactiveTrackColor: Colors.grey.shade400,
        ),
      ),
    );
  }

  Widget _buildDropdownTile(
    String title,
    IconData icon,
    String value,
    List<String> items,
    Function(String?) onChanged,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white24),
      ),
      child: ListTile(
        leading: Icon(icon, color: Colors.white),
        title: Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        trailing: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            dropdownColor: AppColors.card,
            value: value,
            icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
            items: items
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                .toList(),
            onChanged: onChanged,
          ),
        ),
      ),
    );
  }

  Widget _buildActionTile(
    String title,
    IconData icon,
    VoidCallback onTap, {
    bool isDanger = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: Colors.white24),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon, color: isDanger ? Colors.redAccent : Colors.white),
        title: Text(
          title,
          style: TextStyle(
            color: isDanger ? Colors.redAccent : Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.white54),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Center(
              child: SizedBox(
                width: ResponsiveHelper.getMaxContentWidth(
                  constraints.maxWidth,
                ),
                height: double.infinity,
                child: Container(
                  width: double.infinity,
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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // HEADER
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
                                    'PENGATURAN',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      letterSpacing: 1,
                                    ),
                                  ),
                                  Text(
                                    'APLIKASI',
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
                          const SizedBox(height: 35),

                          // ==========================================
                          // 1. BAGIAN PRINTER THERMAL
                          // ==========================================
                          const Row(
                            children: [
                              Icon(
                                Icons.print,
                                color: Colors.white70,
                                size: 20,
                              ),
                              SizedBox(width: 8),
                              CustomLabel(
                                text: 'PRINTER BLUETOOTH',
                                isBold: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: Column(
                              children: [
                                // 1. Indikator Sistem Bluetooth
                                Row(
                                  children: [
                                    Icon(
                                      _isBluetoothOn
                                          ? Icons.bluetooth
                                          : Icons.bluetooth_disabled,
                                      color: _isBluetoothOn
                                          ? Colors.lightBlueAccent
                                          : Colors.redAccent,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        _isBluetoothOn
                                            ? 'Sistem Bluetooth: AKTIF'
                                            : 'Sistem Bluetooth: MATI',
                                        style: TextStyle(
                                          color: _isBluetoothOn
                                              ? Colors.lightBlueAccent
                                              : Colors.redAccent,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),

                                // 2. Jika Bluetooth Mati -> Tombol ke Pengaturan
                                if (!_isBluetoothOn)
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton.icon(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.lightBlue,
                                        minimumSize: const Size(0, 45),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.settings_bluetooth,
                                        color: Colors.white,
                                      ),
                                      label: const Text(
                                        'Buka Setelan Bluetooth',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      onPressed: () async {
                                        NotificationHelper.showToast(
                                          context,
                                          'Membuka setelan perangkat...',
                                          isError: false,
                                        );
                                        AppSettings.openAppSettings(
                                          type: AppSettingsType.bluetooth,
                                        );
                                      },
                                    ),
                                  ),

                                // 3. Jika Bluetooth Hidup -> Tampilkan Dropdown & Koneksi
                                if (_isBluetoothOn) ...[
                                  _connected
                                      ? Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                            vertical: 14,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.check_circle,
                                                color: AppColors.success,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  "Terhubung: ${_selectedDevice?.name ?? 'Tanpa Nama'}",
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.black,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        )
                                      : Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 16,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(
                                              15,
                                            ),
                                          ),
                                          child: DropdownButtonHideUnderline(
                                            child:
                                                DropdownButton<BluetoothDevice>(
                                                  isExpanded: true,
                                                  hint: const Text(
                                                    "Pilih Printer Anda...",
                                                    style: TextStyle(
                                                      fontSize: 14,
                                                    ),
                                                  ),
                                                  value: _selectedDevice,
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.bold,
                                                    color: Colors.black,
                                                  ),
                                                  items: _devices.map((device) {
                                                    return DropdownMenuItem(
                                                      value: device,
                                                      child: Text(
                                                        device.name ??
                                                            "Tanpa Nama",
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    );
                                                  }).toList(),
                                                  onChanged: (device) {
                                                    setState(
                                                      () => _selectedDevice =
                                                          device,
                                                    );
                                                  },
                                                ),
                                          ),
                                        ),
                                  const SizedBox(height: 16),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.success,
                                            minimumSize: const Size(0, 45),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            elevation: _connected ? 0 : 4,
                                          ),
                                          onPressed: _connected
                                              ? null
                                              : _connect,
                                          child: const Text(
                                            'HUBUNGKAN',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: ElevatedButton(
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.error,
                                            minimumSize: const Size(0, 45),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            elevation: _connected ? 4 : 0,
                                          ),
                                          onPressed: _connected
                                              ? _disconnect
                                              : null,
                                          child: const Text(
                                            'PUTUSKAN',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),

                                  // Indikator Status & Tombol Test Print
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.black12,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Column(
                                      children: [
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              _connected
                                                  ? Icons.bluetooth_connected
                                                  : Icons.print_disabled,
                                              color: _connected
                                                  ? Colors.greenAccent
                                                  : Colors.redAccent,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              _connected
                                                  ? 'Koneksi Printer: TERHUBUNG'
                                                  : 'Koneksi Printer: TERPUTUS',
                                              style: TextStyle(
                                                color: _connected
                                                    ? Colors.greenAccent
                                                    : Colors.redAccent,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (_connected) ...[
                                          const SizedBox(height: 12),
                                          SizedBox(
                                            width: double.infinity,
                                            child: OutlinedButton.icon(
                                              style: OutlinedButton.styleFrom(
                                                side: const BorderSide(
                                                  color: Colors.white70,
                                                ),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                              ),
                                              icon: const Icon(
                                                Icons.receipt_long,
                                                color: Colors.white,
                                              ),
                                              label: const Text(
                                                'TEST PRINT',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              onPressed: _testPrint,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),

                          const SizedBox(height: 35),

                          // ==========================================
                          // 2. BAGIAN PREFERENSI APLIKASI
                          // ==========================================
                          const Row(
                            children: [
                              Icon(Icons.tune, color: Colors.white70, size: 20),
                              SizedBox(width: 8),
                              CustomLabel(
                                text: 'PREFERENSI APLIKASI',
                                isBold: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          _buildSwitchTile(
                            'Suara & Nada Dering',
                            Icons.volume_up,
                            _isSoundActive,
                            (val) {
                              setState(() => _isSoundActive = val);
                            },
                          ),

                          _buildSwitchTile(
                            'Mode Gelap (Dark Mode)',
                            Icons.dark_mode,
                            _isDarkMode,
                            (val) {
                              setState(() => _isDarkMode = val);
                            },
                          ),

                          if (!kIsWeb && (Platform.isAndroid || Platform.isIOS))
                            _buildSwitchTile(
                              'Login Manajemen dengan Fingerprint',
                              Icons.fingerprint,
                              _isFingerprintEnabled,
                              (val) {
                                _toggleFingerprint(val);
                              },
                            ),

                          _buildDropdownTile(
                            'Bahasa Aplikasi',
                            Icons.language,
                            _selectedLanguage,
                            _languages,
                            (val) {
                              if (val != null) {
                                setState(() => _selectedLanguage = val);
                              }
                            },
                          ),

                          const SizedBox(height: 35),

                          // ==========================================
                          // 3. BAGIAN SISTEM & INFO
                          // ==========================================
                          const Row(
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: Colors.white70,
                                size: 20,
                              ),
                              SizedBox(width: 8),
                              CustomLabel(text: 'SISTEM & INFO', isBold: true),
                            ],
                          ),
                          const SizedBox(height: 12),

                          _buildActionTile(
                            'Hapus Cache Aplikasi',
                            Icons.cleaning_services,
                            () {
                              NotificationHelper.showToast(
                                context,
                                'Cache aplikasi berhasil dibersihkan!',
                                isError: false,
                              );
                            },
                          ),

                          Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(15),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const ListTile(
                              leading: Icon(
                                Icons.verified,
                                color: Colors.white,
                              ),
                              title: Text(
                                'Versi Aplikasi',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                ),
                              ),
                              trailing: Text(
                                'v1.0.0 (Enterprise)',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 20),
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


