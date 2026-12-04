import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class ResidentsScreen extends StatefulWidget {
  const ResidentsScreen({super.key});

  @override
  State<ResidentsScreen> createState() => _ResidentsScreenState();
}

class _ResidentsScreenState extends State<ResidentsScreen> {
  List<dynamic> _residents = [];
  bool _loading = true;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadResidents();
  }

  Future<void> _loadResidents() async {
    setState(() => _loading = true);
    try {
      final data = await ApiService.getResidents();
      if (mounted) setState(() => _residents = data);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _confirmDelete(Map<String, dynamic> resident) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardWhite,
        title: const Text('Hapus Akun Mahasiswa?', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Text(
          'Akun "${resident['name']}" (NIM: ${resident['nim'] ?? '-'}) beserta seluruh riwayat booking dan laporannya akan dihapus permanen. Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerText),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ya, Hapus Permanen'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    final res = await ApiService.deleteResident(resident['id'] as int);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: res['status'] == true ? AppColors.successText : AppColors.dangerText,
        content: Text(res['message']?.toString() ?? 'Proses selesai'),
      ),
    );
    _loadResidents();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _residents.where((r) {
      final item = r as Map<String, dynamic>;
      final q = _search.toLowerCase();
      if (q.isEmpty) return true;
      final name = (item['name'] ?? '').toString().toLowerCase();
      final nim = (item['nim'] ?? '').toString().toLowerCase();
      final email = (item['email'] ?? '').toString().toLowerCase();
      return name.contains(q) || nim.contains(q) || email.contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(
        backgroundColor: AppColors.bgCream,
        title: const Text(
          'Kelola Akun Penghuni',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: double.infinity),
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: AppColors.primaryNavy))
              : RefreshIndicator(
                  onRefresh: _loadResidents,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      TextField(
                        onChanged: (v) => setState(() => _search = v),
                        decoration: InputDecoration(
                          hintText: 'Cari nama, NIM, atau email mahasiswa...',
                          prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
                          filled: true,
                          fillColor: AppColors.cardWhite,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.borderLight),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Total Akun Terdaftar: ${filtered.length} mahasiswa',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 10),
                      if (filtered.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppColors.cardWhite,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: const Center(
                            child: Text('Tidak ada data akun mahasiswa.', style: TextStyle(color: AppColors.textSecondary)),
                          ),
                        ),
                      ...filtered.map((r) {
                        final item = r as Map<String, dynamic>;
                        final bookings = (item['bookings'] as List<dynamic>?) ?? [];
                        final latestBooking = bookings.isNotEmpty ? bookings.first as Map<String, dynamic> : null;
                        final roomNum = latestBooking?['room']?['room_number'];

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: AppColors.cardWhite,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: AppColors.primaryNavy,
                                child: Text(
                                  (item['name']?.toString().isNotEmpty == true)
                                      ? item['name'].toString()[0].toUpperCase()
                                      : 'M',
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item['name']?.toString() ?? '-',
                                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: AppColors.textPrimary),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'NIM: ${item['nim'] ?? '-'} • ${item['jurusan'] ?? '-'}',
                                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: roomNum != null ? AppColors.successBg : AppColors.bgCream,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        roomNum != null
                                            ? 'Kamar $roomNum (${latestBooking!['status']})'
                                            : 'Belum memiliki kamar',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.bold,
                                          color: roomNum != null ? AppColors.successText : AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Hapus Akun',
                                onPressed: () => _confirmDelete(item),
                                icon: const Icon(Icons.delete_outline_rounded, color: AppColors.dangerText),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}
