import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';

class ReportsScreen extends StatefulWidget {
  final bool isAdmin;
  final String defaultRoom;

  const ReportsScreen({
    super.key,
    required this.isAdmin,
    required this.defaultRoom,
  });

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  List<dynamic> _reports = [];
  bool _loading = true;
  String _filter = 'Semua';

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  Future<void> _loadReports() async {
    setState(() => _loading = true);
    try {
      final data = await ApiService.getReports();
      if (mounted) setState(() => _reports = data);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  void _openCreateReportModal() {
    final roomCtrl = TextEditingController(
      text: widget.defaultRoom.contains('Belum') ? 'A-101' : widget.defaultRoom,
    );
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardWhite,
        title: const Text('Buat Laporan Kerusakan', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: roomCtrl,
              decoration: const InputDecoration(labelText: 'Nomor Kamar (mis: B-201)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Judul Keluhan (mis: AC tidak dingin)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Deskripsi Detail Kerusakan'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty || descCtrl.text.trim().isEmpty) return;
              Navigator.pop(ctx);
              final res = await ApiService.createReport(
                roomNumber: roomCtrl.text.trim(),
                title: titleCtrl.text.trim(),
                description: descCtrl.text.trim(),
              );
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(res['message']?.toString() ?? 'Laporan berhasil dikirim')),
              );
              _loadReports();
            },
            child: const Text('Kirim Laporan'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _reports.where((r) {
      final item = r as Map<String, dynamic>;
      if (_filter == 'Diproses') return item['status'] == 'diproses';
      if (_filter == 'Selesai') return item['status'] == 'selesai';
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.bgCream,
      appBar: AppBar(
        backgroundColor: AppColors.bgCream,
        title: Text(
          widget.isAdmin ? 'Kelola Laporan Fasilitas' : 'Laporan Kerusakan Saya',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        actions: [
          if (!widget.isAdmin)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
                onPressed: _openCreateReportModal,
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Lapor', style: TextStyle(fontSize: 12)),
              ),
            ),
        ],
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: double.infinity),
          child: _loading
              ? const Center(child: CircularProgressIndicator(color: AppColors.primaryNavy))
              : RefreshIndicator(
                  onRefresh: _loadReports,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      // Filter Chip
                      Row(
                        children: ['Semua', 'Diproses', 'Selesai'].map((chip) {
                          final active = _filter == chip;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(chip),
                              selected: active,
                              selectedColor: AppColors.primaryNavy,
                              backgroundColor: AppColors.cardWhite,
                              labelStyle: TextStyle(
                                color: active ? Colors.white : AppColors.textPrimary,
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                              onSelected: (_) => setState(() => _filter = chip),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),

                      if (filtered.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppColors.cardWhite,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.borderLight),
                          ),
                          child: const Column(
                            children: [
                              Icon(Icons.build_circle_outlined, size: 42, color: AppColors.textSecondary),
                              SizedBox(height: 8),
                              Text(
                                'Belum ada laporan kerusakan pada kategori ini.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                              ),
                            ],
                          ),
                        ),

                      ...filtered.map((rep) {
                        final item = rep as Map<String, dynamic>;
                        final status = item['status'].toString();
                        final isDone = status == 'selesai';
                        final reporter = item['user'] as Map<String, dynamic>?;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.cardWarm,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Kamar ${item['room_number']}',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.accentGoldDark),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isDone ? AppColors.successBg : AppColors.warningBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      status.toUpperCase(),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: isDone ? AppColors.successText : AppColors.warningText,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                item['title']?.toString() ?? '',
                                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.primaryNavy),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item['description']?.toString() ?? '',
                                style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary, height: 1.4),
                              ),
                              if (widget.isAdmin && reporter != null) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Pelapor: ${reporter['name']} (NIM: ${reporter['nim'] ?? '-'})',
                                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                                ),
                              ],
                              if (widget.isAdmin && !isDone) ...[
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  height: 38,
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(backgroundColor: AppColors.successText),
                                    onPressed: () async {
                                      final res = await ApiService.updateReportStatus(item['id'] as int, 'selesai');
                                      if (!mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(content: Text(res['message']?.toString() ?? 'Laporan selesai')),
                                      );
                                      _loadReports();
                                    },
                                    icon: const Icon(Icons.check_circle_outline, size: 16),
                                    label: const Text('Tandai Selesai Diperbaiki', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  ),
                                ),
                              ],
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
