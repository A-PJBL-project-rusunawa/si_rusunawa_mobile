import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/room_image.dart';
import 'payment_screen.dart';

class BookingDetailScreen extends StatefulWidget {
  final Map<String, dynamic> booking;
  final bool isAdmin;

  const BookingDetailScreen({
    super.key,
    required this.booking,
    required this.isAdmin,
  });

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  late Map<String, dynamic> _item;
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    _item = Map<String, dynamic>.from(widget.booking);
  }

  String _formatRp(dynamic amount) {
    final val = (amount is num) ? amount.toInt() : (int.tryParse(amount?.toString() ?? '0') ?? 0);
    final s = val.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return 'Rp $buf';
  }

  String get _invoiceNumber {
    final id = int.tryParse(_item['id']?.toString() ?? '1') ?? 1;
    return 'INV-RSN-2026-${id.toString().padLeft(4, '0')}';
  }

  Future<void> _handleVerifyPayment(String action) async {
    setState(() => _processing = true);
    final bookingId = int.tryParse(_item['id']?.toString() ?? '0') ?? 0;
    final res = await ApiService.verifyPayment(bookingId, action);
    if (!mounted) return;
    setState(() => _processing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res['message']?.toString() ?? 'Selesai')),
    );
    if (res['status'] == true && res['data'] is Map) {
      setState(() => _item = Map<String, dynamic>.from(res['data'] as Map));
    }
  }

  Future<void> _handleUpdateStatus(String newStatus) async {
    setState(() => _processing = true);
    final bookingId = int.tryParse(_item['id']?.toString() ?? '0') ?? 0;
    final res = await ApiService.updateBookingStatus(bookingId, newStatus);
    if (!mounted) return;
    setState(() => _processing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res['message']?.toString() ?? 'Status diperbarui')),
    );
    if (res['status'] == true && res['data'] is Map) {
      setState(() => _item = Map<String, dynamic>.from(res['data'] as Map));
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = _item['room'] is Map ? Map<String, dynamic>.from(_item['room'] as Map) : null;
    final user = _item['user'] is Map ? Map<String, dynamic>.from(_item['user'] as Map) : null;
    final status = _item['status']?.toString() ?? 'pending';
    final payStatus = _item['payment_status']?.toString() ?? 'belum_bayar';
    final paid = payStatus == 'lunas';
    final waitingPayVerify = payStatus == 'menunggu_verifikasi';

    final rent = (_item['total_price'] is num)
        ? (_item['total_price'] as num).toInt()
        : (int.tryParse(_item['total_price']?.toString() ?? '0') ?? 0);
    final deposit = (_item['deposit_amount'] is num)
        ? (_item['deposit_amount'] as num).toInt()
        : (int.tryParse(_item['deposit_amount']?.toString() ?? '200000') ?? 200000);
    final grandTotal = rent + deposit;

    final rawProofRef = _item['payment_reference']?.toString().trim() ?? '';
    final proofRef = rawProofRef.contains('/storage/') && !rawProofRef.contains('/api/storage/')
        ? rawProofRef.replaceFirst('/storage/', '/api/storage/')
        : rawProofRef;
    final isProofImageUrl = proofRef.startsWith('http://') || proofRef.startsWith('https://');

    return WillPopScope(
      onWillPop: () async {
        Navigator.pop(context, true);
        return false;
      },
      child: Scaffold(
        backgroundColor: AppColors.bgCream,
        appBar: AppBar(
          backgroundColor: AppColors.bgCream,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.pop(context, true),
          ),
          title: const Text('Detail Booking & Hunian', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        ),
        body: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: double.infinity),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.primaryNavy, Color(0xFF2B5282)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _invoiceNumber,
                            style: const TextStyle(color: AppColors.accentGold, fontWeight: FontWeight.bold, fontSize: 12.5),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              status.toUpperCase().replaceAll('_', ' '),
                              style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Kamar ${room?['room_number'] ?? '-'} • ${room?['building'] ?? 'Gedung A'}',
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Lantai ${room?['floor'] ?? '-'} • Kategori ${room?['gender_type'] ?? '-'} • Durasi ${_item['duration_months']} Bulan',
                        style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Jadwal & Riwayat Kehadiran', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _dateBox(
                              label: 'TANGGAL CHECK-IN',
                              dateValue: _item['check_in_date']?.toString() ?? '-',
                              actualTime: _item['actual_checked_in_at']?.toString(),
                              accent: AppColors.primaryNavy,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _dateBox(
                              label: 'TANGGAL CHECK-OUT',
                              dateValue: _item['check_out_date']?.toString() ?? '-',
                              actualTime: _item['actual_checked_out_at']?.toString(),
                              accent: AppColors.dangerText,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Tahapan Proses Booking', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 12),
                      _stepTile(
                        done: true,
                        title: '1. Pengajuan Kamar Dibuat',
                        subtitle: 'Kamar ${room?['room_number'] ?? '-'} untuk ${_item['duration_months']} bulan',
                      ),
                      _stepTile(
                        done: paid,
                        inProgress: waitingPayVerify,
                        title: '2. Pembayaran & Verifikasi',
                        subtitle: paid
                            ? 'Lunas via ${_item['payment_method'] ?? '-'}'
                            : (waitingPayVerify
                                ? 'Bukti E-Wallet menunggu konfirmasi Admin'
                                : 'Menunggu pembayaran dari mahasiswa'),
                      ),
                      _stepTile(
                        done: status == 'disetujui' || status == 'checked_in' || status == 'checked_out',
                        inProgress: paid && status == 'pending',
                        title: '3. Persetujuan Kamar oleh Admin',
                        subtitle: status == 'ditolak'
                            ? 'Pengajuan ditolak oleh Admin'
                            : (status == 'disetujui' || status == 'checked_in' || status == 'checked_out')
                                ? 'Kamar disetujui & kunci siap diserahkan'
                                : 'Menunggu ACC Admin setelah pembayaran Lunas',
                      ),
                      _stepTile(
                        done: status == 'checked_in' || status == 'checked_out',
                        inProgress: status == 'disetujui',
                        title: '4. Check-In Masuk Asrama',
                        subtitle: _item['actual_checked_in_at'] != null
                            ? 'Tercatat masuk: ${_item['actual_checked_in_at']}'
                            : 'Konfirmasi saat tiba di Rusunawa (${_item['check_in_date']})',
                      ),
                      _stepTile(
                        done: status == 'checked_out',
                        inProgress: status == 'checked_in',
                        isLast: true,
                        title: '5. Check-Out & Pengembalian Kunci',
                        subtitle: _item['actual_checked_out_at'] != null
                            ? 'Selesai keluar: ${_item['actual_checked_out_at']}'
                            : 'Jadwal berakhir masa sewa: ${_item['check_out_date']}',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Data Penghuni & Unit Kamar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 12),
                      if (room != null) ...[
                        Row(
                          children: [
                            RoomImage(
                              roomNumber: room['room_number'].toString(),
                              imageUrl: room['image_url']?.toString(),
                              width: 64,
                              height: 64,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Kamar ${room['room_number']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                  Text('${room['building']} • Lantai ${room['floor']}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                  Text('${_formatRp(room['price_per_month'])} / bulan', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.accentGoldDark)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 22, color: AppColors.borderLight),
                      ],
                      _detailRow('Nama Penghuni', user?['name']?.toString() ?? '-'),
                      _detailRow('NIM', user?['nim']?.toString() ?? '-'),
                      _detailRow('Jurusan', user?['jurusan']?.toString() ?? '-'),
                      _detailRow('No. Telepon', user?['phone']?.toString() ?? '-'),
                      if (_item['notes'] != null && _item['notes'].toString().trim().isNotEmpty)
                        _detailRow('Catatan', _item['notes'].toString()),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Rincian Pembayaran', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: paid ? AppColors.successBg : AppColors.warningBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              paid ? 'LUNAS' : (waitingPayVerify ? 'MENUNGGU VERIFIKASI' : 'BELUM BAYAR'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: paid ? AppColors.successText : AppColors.warningText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _detailRow('Biaya Sewa (${_item['duration_months']} bln)', _formatRp(rent)),
                      _detailRow('Deposit Jaminan Kunci', _formatRp(deposit)),
                      const Divider(height: 18, color: AppColors.borderLight),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Pembayaran', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.5)),
                          Text(
                            _formatRp(grandTotal),
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppColors.primaryNavy),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _detailRow('Metode Pembayaran', _item['payment_method']?.toString() ?? 'Belum dipilih'),

                      if (isProofImageUrl) ...[
                        const SizedBox(height: 12),
                        const Text(
                          'Bukti Pembayaran E-Wallet:',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            proofRef,
                            width: double.infinity,
                            height: 220,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              padding: const EdgeInsets.all(14),
                              color: AppColors.bgCream,
                              child: Text('Bukti terlampir: $proofRef', style: const TextStyle(fontSize: 11.5)),
                            ),
                          ),
                        ),
                      ] else if (proofRef.isNotEmpty) ...[
                        _detailRow('Referensi Transaksi', proofRef),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                if (_processing)
                  const Center(child: CircularProgressIndicator(color: AppColors.primaryNavy))
                else ...[
                  if (!widget.isAdmin && payStatus == 'belum_bayar' && room != null && status != 'ditolak' && status != 'checked_out')
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accentGold,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () async {
                          final ok = await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PaymentScreen(booking: _item, room: room),
                            ),
                          );
                          if (ok == true && mounted) {
                            Navigator.pop(context, true);
                          }
                        },
                        icon: const Icon(Icons.payment),
                        label: const Text('Lanjutkan Pembayaran Sekarang', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),

                  if (widget.isAdmin && waitingPayVerify) ...[
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: AppColors.successText),
                              onPressed: () => _handleVerifyPayment('approve'),
                              icon: const Icon(Icons.check_circle_outline, size: 18),
                              label: const Text('Konfirmasi Lunas', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.dangerText)),
                              onPressed: () => _handleVerifyPayment('reject'),
                              child: const Text('Tolak Bukti', style: TextStyle(color: AppColors.dangerText, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  if (widget.isAdmin && status == 'pending' && paid) ...[
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
                              onPressed: () => _handleUpdateStatus('disetujui'),
                              child: const Text('Setujui Booking Kamar', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.dangerText)),
                              onPressed: () => _handleUpdateStatus('ditolak'),
                              child: const Text('Tolak', style: TextStyle(color: AppColors.dangerText, fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  if (status == 'disetujui')
                    SizedBox(
                      height: 48,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryNavy,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => _handleUpdateStatus('checked_in'),
                        icon: const Icon(Icons.login_rounded),
                        label: const Text('Konfirmasi Check-In Masuk Kamar', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),

                  if (status == 'checked_in')
                    SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppColors.dangerText, width: 1.5),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () => _handleUpdateStatus('checked_out'),
                        icon: const Icon(Icons.logout_rounded, color: AppColors.dangerText),
                        label: const Text(
                          'Konfirmasi Check-Out & Selesai Sewa',
                          style: TextStyle(color: AppColors.dangerText, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dateBox({
    required String label,
    required String dateValue,
    String? actualTime,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bgCream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
          const SizedBox(height: 4),
          Text(dateValue, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: accent)),
          if (actualTime != null) ...[
            const SizedBox(height: 4),
            Text(
              'Aktual: $actualTime',
              style: const TextStyle(fontSize: 10, color: AppColors.successText, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stepTile({
    required bool done,
    bool inProgress = false,
    bool isLast = false,
    required String title,
    required String subtitle,
  }) {
    final color = done
        ? AppColors.successText
        : (inProgress ? AppColors.accentGoldDark : AppColors.textSecondary.withOpacity(0.5));

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Icon(
              done ? Icons.check_circle : (inProgress ? Icons.radio_button_checked : Icons.radio_button_unchecked),
              size: 20,
              color: color,
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 28,
                color: done ? AppColors.successText : AppColors.borderLight,
              ),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: done || inProgress ? AppColors.textPrimary : AppColors.textSecondary)),
                Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
