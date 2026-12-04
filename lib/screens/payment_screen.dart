import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class PaymentScreen extends StatefulWidget {
  final Map<String, dynamic> booking;
  final Map<String, dynamic> room;

  const PaymentScreen({
    super.key,
    required this.booking,
    required this.room,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _selectedChannel = 'VA_BSI';
  bool _paying = false;

  Uint8List? _proofBytes;
  String? _proofFileName;
  String? _proofBase64;
  final ImagePicker _picker = ImagePicker();

  final List<Map<String, dynamic>> _channels = [
    {
      'code': 'VA_BSI',
      'group': 'Virtual Account (Verifikasi Otomatis)',
      'title': 'BSI Virtual Account',
      'subtitle': 'Bank Syariah Indonesia • Otomatis terverifikasi Lunas seketika',
      'account': '900120260004192',
      'holder': 'Rusunawa Universitas (BSI VA)',
      'is_va': true,
      'icon': Icons.account_balance_rounded,
    },
    {
      'code': 'EW_DANA',
      'group': 'E-Wallet (Upload Bukti Struk)',
      'title': 'DANA',
      'subtitle': 'Transfer ke nomor pengelola lalu upload struk pembayaran',
      'account': '0812-6900-2026',
      'holder': 'Bendahara Rusunawa',
      'is_va': false,
      'icon': Icons.account_balance_wallet_rounded,
    },
    {
      'code': 'EW_OVO',
      'group': 'E-Wallet (Upload Bukti Struk)',
      'title': 'OVO',
      'subtitle': 'Transfer ke nomor pengelola lalu upload struk pembayaran',
      'account': '0812-6900-2026',
      'holder': 'Bendahara Rusunawa',
      'is_va': false,
      'icon': Icons.account_balance_wallet_rounded,
    },
    {
      'code': 'EW_GOPAY',
      'group': 'E-Wallet (Upload Bukti Struk)',
      'title': 'GoPay',
      'subtitle': 'Transfer ke nomor pengelola lalu upload struk pembayaran',
      'account': '0812-6900-2026',
      'holder': 'Bendahara Rusunawa',
      'is_va': false,
      'icon': Icons.account_balance_wallet_rounded,
    },
    {
      'code': 'EW_SHOPEE',
      'group': 'E-Wallet (Upload Bukti Struk)',
      'title': 'ShopeePay',
      'subtitle': 'Transfer ke nomor pengelola lalu upload struk pembayaran',
      'account': '0812-6900-2026',
      'holder': 'Bendahara Rusunawa',
      'is_va': false,
      'icon': Icons.account_balance_wallet_rounded,
    },
  ];

  Map<String, dynamic> get _currentChannel =>
      _channels.firstWhere((c) => c['code'] == _selectedChannel);

  String _formatRp(num amount) {
    final s = amount.toInt().toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
      buf.write(s[i]);
    }
    return 'Rp $buf';
  }

  Future<void> _pickProofImage() async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: double.infinity,
      );
      if (picked == null) return;

      final bytes = await picked.readAsBytes();
      final ext = picked.name.split('.').last.toLowerCase();
      final mimeExt = (ext == 'jpg' || ext == 'jpeg' || ext == 'png' || ext == 'webp') ? ext : 'png';
      final b64 = 'data:image/$mimeExt;base64,${base64Encode(bytes)}';

      setState(() {
        _proofBytes = bytes;
        _proofFileName = picked.name;
        _proofBase64 = b64;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih gambar struk: $e')),
      );
    }
  }

  Future<void> _processPayment() async {
    final ch = _currentChannel;
    final isVa = ch['is_va'] == true;

    if (!isVa && (_proofBase64 == null || _proofBase64!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.dangerText,
          content: Text('Silakan upload foto/screenshot struk pembayaran E-Wallet terlebih dahulu.'),
        ),
      );
      return;
    }

    setState(() => _paying = true);
    try {
      final bookingId = int.tryParse(widget.booking['id']?.toString() ?? '0') ?? 0;
      final res = await ApiService.payBooking(
        bookingId,
        ch['title'].toString(),
        paymentReference: isVa ? 'VA-BSI-AUTO-${ch['account']}' : null,
        proofBase64: isVa ? null : _proofBase64,
      );
      if (!mounted) return;
      if (res['status'] == true) {
        final autoVerified = res['auto_verified'] == true;
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.cardWhite,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                Icon(
                  autoVerified ? Icons.check_circle : Icons.hourglass_top_rounded,
                  color: autoVerified ? AppColors.successText : AppColors.accentGoldDark,
                  size: 28,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    autoVerified ? 'Pembayaran Lunas!' : 'Struk Terunggah!',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                  ),
                ),
              ],
            ),
            content: Text(
              res['message']?.toString() ?? 'Pembayaran diproses.',
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
            actions: [
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Lihat Status Booking'),
              ),
            ],
          ),
        );
        if (!mounted) return;
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(res['message']?.toString() ?? 'Pembayaran gagal')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rent = (widget.booking['total_price'] is num)
        ? (widget.booking['total_price'] as num).toInt()
        : (int.tryParse(widget.booking['total_price']?.toString() ?? '0') ?? 0);
    final deposit = (widget.booking['deposit_amount'] is num)
        ? (widget.booking['deposit_amount'] as num).toInt()
        : (int.tryParse(widget.booking['deposit_amount']?.toString() ?? '200000') ?? 200000);
    final grandTotal = rent + deposit;
    final ch = _currentChannel;
    final isVa = ch['is_va'] == true;

    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(
        backgroundColor: AppColors.bgCream,
        title: const Text('Pembayaran Booking', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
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
                  color: AppColors.cardWhite,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Kamar ${widget.room['room_number']}',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: AppColors.primaryNavy),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.warningBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'MENUNGGU PEMBAYARAN',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.warningText),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Check-in: ${widget.booking['check_in_date']} • Check-out: ${widget.booking['check_out_date']} (${widget.booking['duration_months']} bln)',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const Divider(height: 22, color: AppColors.borderLight),
                    _rowPrice('Biaya Sewa Kamar', _formatRp(rent)),
                    const SizedBox(height: 6),
                    _rowPrice('Deposit Jaminan Kunci', _formatRp(deposit)),
                    const Divider(height: 20, color: AppColors.borderLight),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Tagihan', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        Text(
                          _formatRp(grandTotal),
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: AppColors.accentGoldDark),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              const Text('Pilih Metode Pembayaran', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              const Text(
                'BSI Virtual Account terverifikasi otomatis; E-Wallet wajib upload struk bukti transfer.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),

              ..._channels.map((item) {
                final selected = _selectedChannel == item['code'];
                final itemIsVa = item['is_va'] == true;
                return GestureDetector(
                  onTap: () => setState(() => _selectedChannel = item['code'].toString()),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.cardWhite,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected ? AppColors.primaryNavy : AppColors.borderLight,
                        width: selected ? 1.8 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: itemIsVa ? AppColors.cardWarm : const Color(0xFFE0F2FE),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            item['icon'] as IconData,
                            color: itemIsVa ? AppColors.primaryNavy : const Color(0xFF0369A1),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      item['title'].toString(),
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: itemIsVa ? AppColors.successBg : AppColors.warningBg,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      itemIsVa ? 'OTOMATIS' : 'UPLOAD STRUK',
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                        color: itemIsVa ? AppColors.successText : AppColors.warningText,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(item['subtitle'].toString(), style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                        Icon(
                          selected ? Icons.radio_button_checked : Icons.radio_button_off,
                          color: selected ? AppColors.primaryNavy : AppColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                );
              }),

              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.cardWhite,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.accentGold),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isVa ? 'Nomor BSI Virtual Account Tujuan' : 'Nomor Tujuan ${ch['title']}',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          ch['account'].toString(),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primaryNavy, letterSpacing: 0.6),
                        ),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            side: const BorderSide(color: AppColors.primaryNavy),
                          ),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: ch['account'].toString()));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Nomor tujuan berhasil disalin!')),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 15, color: AppColors.primaryNavy),
                          label: const Text('Salin', style: TextStyle(fontSize: 12, color: AppColors.primaryNavy)),
                        ),
                      ],
                    ),
                    Text('Atas Nama: ${ch['holder']}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),

                    if (!isVa) ...[
                      const Divider(height: 22, color: AppColors.borderLight),
                      const Text(
                        'Upload Struk Bukti Pembayaran (Screenshot / Foto Struk)',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primaryNavy),
                      ),
                      const SizedBox(height: 8),

                      if (_proofBytes != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.memory(
                            _proofBytes!,
                            width: double.infinity,
                            height: 210,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                _proofFileName ?? 'struk_pembayaran.png',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.successText),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _pickProofImage,
                              icon: const Icon(Icons.refresh, size: 16),
                              label: const Text('Ganti Struk'),
                            ),
                          ],
                        ),
                      ] else ...[
                        GestureDetector(
                          onTap: _pickProofImage,
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
                            decoration: BoxDecoration(
                              color: AppColors.bgCream,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.primaryNavy.withOpacity(0.4), width: 1.3),
                            ),
                            child: const Column(
                              children: [
                                Icon(Icons.receipt_long_outlined, size: 36, color: AppColors.primaryNavy),
                                SizedBox(height: 8),
                                Text(
                                  'Pilih Gambar Struk Pembayaran',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: AppColors.primaryNavy),
                                ),
                                SizedBox(height: 3),
                                Text(
                                  'Format JPG, PNG, atau WEBP (Maks. 5 MB)',
                                  style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 22),
              SizedBox(
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryNavy,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _paying ? null : _processPayment,
                  child: _paying
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : Text(
                          isVa
                              ? 'Konfirmasi Bayar ${_formatRp(grandTotal)}'
                              : 'Kirim Struk Pembayaran',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _rowPrice(String label, String val) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        Text(val, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
      ],
    );
  }
}
