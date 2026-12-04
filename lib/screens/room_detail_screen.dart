import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/room_image.dart';
import 'payment_screen.dart';

class RoomDetailScreen extends StatefulWidget {
  final Map<String, dynamic> room;
  final bool isAdmin;
  final Map<String, dynamic>? activeBooking;

  const RoomDetailScreen({
    super.key,
    required this.room,
    required this.isAdmin,
    this.activeBooking,
  });

  @override
  State<RoomDetailScreen> createState() => _RoomDetailScreenState();
}

class _RoomDetailScreenState extends State<RoomDetailScreen> {
  final _checkInCtrl = TextEditingController(text: '01/12/2026');
  final _notesCtrl = TextEditingController();
  int _durationMonths = 3;
  bool _submitting = false;

  String _formatRp(num amount) {
    final s = amount.toInt().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return 'Rp $buf';
  }

  Future<void> _pickCheckInDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: DateTime(now.year + 2),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primaryNavy,
              onPrimary: Colors.white,
              surface: AppColors.cardWhite,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      final d = picked.day.toString().padLeft(2, '0');
      final m = picked.month.toString().padLeft(2, '0');
      setState(() {
        _checkInCtrl.text = '$d/$m/${picked.year}';
      });
    }
  }

  String _calculateEstimatedCheckOut() {
    try {
      final parts = _checkInCtrl.text.split('/');
      if (parts.length == 3) {
        final day = int.parse(parts[0]);
        final month = int.parse(parts[1]);
        final year = int.parse(parts[2]);
        final dt = DateTime(year, month + _durationMonths, day);
        return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
      }
    } catch (_) {}
    return '-';
  }

  Future<bool> _showGenderConfirmationDialog(String genderType, String roomNum) async {
    final isPutra = genderType.toLowerCase() == 'putra';
    final badgeBg = isPutra ? const Color(0xFFDBEAFE) : const Color(0xFFFCE7F3);
    final badgeFg = isPutra ? const Color(0xFF1D4ED8) : const Color(0xFFBE185D);

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardWhite,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Icon(isPutra ? Icons.male_rounded : Icons.female_rounded, color: badgeFg, size: 26),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Konfirmasi Kategori Kamar',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'KAMAR $roomNum • KHUSUS ${genderType.toUpperCase()}',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: badgeFg),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Pastikan Anda memilih kamar yang sesuai dengan jenis kelamin Anda ($genderType). Booking yang tidak sesuai kategori akan ditolak saat verifikasi.',
              style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, height: 1.4),
            ),
            const SizedBox(height: 10),
            Text(
              'Check-In: ${_checkInCtrl.text} ($_durationMonths bulan)',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Periksa Ulang'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Sudah Sesuai'),
          ),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _submitBooking() async {
    final genderType = widget.room['gender_type']?.toString() ?? 'Putri';
    final roomNum = widget.room['room_number']?.toString() ?? '-';

    final confirmed = await _showGenderConfirmationDialog(genderType, roomNum);
    if (!confirmed) return;

    setState(() => _submitting = true);
    try {
      final res = await ApiService.createBooking(
        roomId: widget.room['id'] as int,
        checkInDate: _checkInCtrl.text.trim(),
        durationMonths: _durationMonths,
        notes: _notesCtrl.text.trim(),
      );
      if (!mounted) return;
      if (res['status'] == true && res['data'] != null) {
        final booking = res['data'] as Map<String, dynamic>;
        final paid = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PaymentScreen(booking: booking, room: widget.room),
          ),
        );
        if (!mounted) return;
        Navigator.pop(context, paid ?? true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Gagal booking')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final available = room['status'] == 'tersedia';
    final facilities = (room['facilities']?.toString() ?? 'Kasur,Meja belajar,WiFi,Lemari berkunci').split(',');
    final price = (room['price_per_month'] as num).toInt();
    final total = price * _durationMonths;
    final hasActive = widget.activeBooking != null;

    final genderType = room['gender_type']?.toString() ?? 'Putri';
    final isPutra = genderType.toLowerCase() == 'putra';
    final genderBg = isPutra ? const Color(0xFFDBEAFE) : const Color(0xFFFCE7F3);
    final genderFg = isPutra ? const Color(0xFF1D4ED8) : const Color(0xFFBE185D);

    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(
        backgroundColor: AppColors.bgCream,
        title: Text('Kamar ${room['room_number']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: double.infinity),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              RoomImage(
                roomNumber: room['room_number'].toString(),
                imageUrl: room['image_url']?.toString(),
                width: double.infinity,
                height: 205,
                borderRadius: BorderRadius.circular(20),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: genderBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: genderFg.withOpacity(0.35)),
                ),
                child: Row(
                  children: [
                    Icon(isPutra ? Icons.male_rounded : Icons.female_rounded, color: genderFg, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Kamar Khusus Penghuni ${genderType.toUpperCase()}',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: genderFg),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        genderType.toUpperCase(),
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: genderFg),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Kamar ${room['room_number']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                      Text(
                        'Lantai ${room['floor']} • Kapasitas ${room['capacity']} orang • ${room['building']}',
                        style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: available ? AppColors.successBg : AppColors.dangerBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      available ? 'Tersedia' : 'Penuh',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: available ? AppColors.successText : AppColors.dangerText,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                '${_formatRp(price)} / bulan',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.accentGoldDark),
              ),
              const SizedBox(height: 12),
              Text(
                room['description']?.toString() ?? 'Kamar nyaman dengan pencahayaan alami dan sirkulasi udara baik.',
                style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary, height: 1.4),
              ),
              const SizedBox(height: 18),
              const Text('Fasilitas Kamar', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: facilities.map((f) {
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.borderLight),
                    ),
                    child: Text(f.trim(), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500)),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
              if (widget.isAdmin) ...[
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
                      const Text('Kontrol Pengelola Kamar', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 6),
                      Text('Terisi saat ini: ${room['occupied']} / ${room['capacity']} penghuni'),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
                          onPressed: () async {
                            final res = await ApiService.toggleRoomStatus(room['id'] as int);
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(res['message'].toString())),
                            );
                            Navigator.pop(context, true);
                          },
                          child: Text(available ? 'Tandai Kamar Penuh' : 'Buka Kamar (Tersedia)'),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (hasActive) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.warningBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.accentGold),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Anda Sudah Memiliki Booking Aktif',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AppColors.warningText),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Akun Anda sedang terdaftar pada Kamar ${widget.activeBooking?['room']?['room_number'] ?? '-'} (Status: ${widget.activeBooking?['status']}). Satu akun hanya dapat memesan 1 kamar aktif.',
                        style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Formulir Pengajuan Booking', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _checkInCtrl,
                        readOnly: true,
                        onTap: _pickCheckInDate,
                        decoration: InputDecoration(
                          labelText: 'Tanggal Check-In',
                          suffixIcon: const Icon(Icons.calendar_month, color: AppColors.primaryNavy),
                          filled: true,
                          fillColor: AppColors.bgCream,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        value: _durationMonths,
                        decoration: InputDecoration(
                          labelText: 'Durasi Sewa',
                          filled: true,
                          fillColor: AppColors.bgCream,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                        items: [1, 3, 6, 12]
                            .map((m) => DropdownMenuItem(value: m, child: Text('$m Bulan')))
                            .toList(),
                        onChanged: (v) => setState(() => _durationMonths = v ?? 3),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.cardWarm,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Estimasi Check-Out:', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                            Text(
                              _calculateEstimatedCheckOut(),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryNavy),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _notesCtrl,
                        decoration: InputDecoration(
                          labelText: 'Catatan Tambahan (opsional)',
                          filled: true,
                          fillColor: AppColors.bgCream,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Estimasi Biaya Sewa:', style: TextStyle(color: AppColors.textSecondary)),
                          Text(
                            _formatRp(total),
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.primaryNavy),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: available ? AppColors.primaryNavy : Colors.grey,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          ),
                          onPressed: (!available || _submitting) ? null : _submitBooking,
                          child: _submitting
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : Text(
                                  available
                                      ? 'Ajukan Booking Kamar ($genderType)'
                                      : 'Kamar Sudah Penuh',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
