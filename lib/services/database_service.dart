import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class DatabaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Generator ID Transaksi Otomatis (Contoh: TRX-202406081530-9999)
  String _generateTrxId() {
    String waktuFormat = DateFormat('yyyyMMddHHmmss').format(DateTime.now());
    String angkaAcak = Random().nextInt(9999).toString().padLeft(4, '0');
    return 'TRX-$waktuFormat-$angkaAcak';
  }

  /// Mengambil daftar rekening asli dari database (jika sewaktu-waktu dibutuhkan)
  Future<List<String>> getDaftarRekening() async {
    try {
      QuerySnapshot snapshot = await _firestore.collection('rekening').get();
      return snapshot.docs.map((doc) => doc.id).toList();
    } catch (e) {
      throw Exception('Gagal mengambil daftar rekening dari database');
    }
  }

  /// FUNGSI INTI DATABASE (Digunakan oleh Tarik, Setor, PPOB, dan Pulsa)
  Future<Map<String, dynamic>> eksekusiTransaksiUtama({
    required Map<String, int>
    saldoChanges, // Daftar rekening dan perubahan saldonya (+/-)
    required String
    rekeningUtama, // Nama rekening/ID yang akan dilacak sisa saldonya untuk struk
    required Map<String, dynamic>
    dataHistori, // Data detail yang akan disimpan ke riwayat
  }) async {
    String trxId = _generateTrxId();
    int sisaSaldoUtama = 0;
    int laciSaldoBaru = 0;

    try {
      // =======================================================================
      // --- RESOLUSI DINAMIS ID DOKUMEN LACI (FIX BUG AUTO-ID) ---
      // =======================================================================
      // Mencari Document ID asli di Firestore yang memiliki nama 'LACI' dan kategori 'CASH'
      String realLaciId = 'LACI'; // Default awal jika tidak ditemukan
      var laciQuery = await _firestore
          .collection('rekening')
          .where('kategori', isEqualTo: 'CASH')
          .where('nama', isEqualTo: 'LACI')
          .limit(1)
          .get();

      if (laciQuery.docs.isNotEmpty) {
        realLaciId = laciQuery
            .docs
            .first
            .id; // Mendapatkan ID acak asli dari database (misal: jK92bMzx)
      }

      // Mentransformasikan map saldoChanges agar menukar kata keras 'LACI' menjadi realLaciId dokumen aslinya
      Map<String, int> finalSaldoChanges = {};
      saldoChanges.forEach((key, value) {
        if (key == 'LACI') {
          finalSaldoChanges[realLaciId] =
              (finalSaldoChanges[realLaciId] ?? 0) + value;
        } else {
          finalSaldoChanges[key] = (finalSaldoChanges[key] ?? 0) + value;
        }
      });

      // Sesuaikan juga variabel penunjuk rekeningUtama jika sebelumnya bernilai 'LACI'
      String finalRekeningUtama = rekeningUtama == 'LACI'
          ? realLaciId
          : rekeningUtama;

      // =======================================================================
      // --- PROSES EKSEKUSI MENGGUNAKAN WRITEBATCH (AMAN, INSTAN, KEBAL ERROR) ---
      // =======================================================================
      WriteBatch batch = _firestore.batch();
      Map<String, int> saldoSaatIni = {};
      Set<String> existingDocs = {};

      // 1. Baca saldo terbaru dari semua rekening yang terlibat sebelum kalkulasi
      for (String id in finalSaldoChanges.keys) {
        DocumentSnapshot doc = await _firestore
            .collection('rekening')
            .doc(id)
            .get();
        if (doc.exists) {
          existingDocs.add(id);
          saldoSaatIni[id] = (doc.data() as Map<String, dynamic>)['saldo'] ?? 0;
        } else {
          saldoSaatIni[id] = 0;
        }
      }

      // Pastikan saldo LACI yang asli ikut terbaca untuk kebutuhan pengembalian data struk
      if (!saldoSaatIni.containsKey(realLaciId)) {
        DocumentSnapshot laciDoc = await _firestore
            .collection('rekening')
            .doc(realLaciId)
            .get();
        if (laciDoc.exists) {
          existingDocs.add(realLaciId);
          saldoSaatIni[realLaciId] =
              (laciDoc.data() as Map<String, dynamic>)['saldo'] ?? 0;
        } else {
          saldoSaatIni[realLaciId] = 0;
        }
      }

      // 2. Hitung Saldo Baru dan Masukkan ke Antrean Batch
      for (String id in finalSaldoChanges.keys) {
        int perubahan = finalSaldoChanges[id]!;
        int saldoLama = saldoSaatIni[id]!;
        int saldoBaru = saldoLama + perubahan;

        DocumentReference ref = _firestore.collection('rekening').doc(id);

        Map<String, dynamic> updateData = {
          'saldo': saldoBaru,
          'waktu_update': FieldValue.serverTimestamp(),
        };

        // Pengaman ekstra: Jika ID dokumen ini baru dibuat paksa oleh sistem
        if (!existingDocs.contains(id)) {
          updateData['nama'] = id == realLaciId ? 'LACI' : id;
          updateData['kategori'] = id == realLaciId ? 'CASH' : '';
        }

        batch.set(ref, updateData, SetOptions(merge: true));

        // Catat nilai akhir untuk dilempar ke struk dialog
        if (id == finalRekeningUtama) sisaSaldoUtama = saldoBaru;
        if (id == realLaciId) laciSaldoBaru = saldoBaru;
      }

      // 3. Simpan Catatan Riwayat Transaksi ke Koleksi
      dataHistori['id_transaksi'] = trxId;
      dataHistori['sisa_saldo'] = sisaSaldoUtama;
      dataHistori['cashier_saldo'] = laciSaldoBaru;
      dataHistori['waktu'] = FieldValue.serverTimestamp();

      DocumentReference txRef = _firestore.collection('transaksi').doc(trxId);
      batch.set(txRef, dataHistori);

      // 4. Tembakkan Batch Secara Bersamaan ke Server Firebase
      await batch.commit();

      return {
        'status': 'success',
        'id_transaksi': trxId,
        'sisa_saldo': sisaSaldoUtama,
        'cashier_saldo': laciSaldoBaru,
      };
    } catch (e) {
      throw Exception('Transaksi Gagal: $e');
    }
  }
}
