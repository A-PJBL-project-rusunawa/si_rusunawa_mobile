import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../widgets/room_image.dart';
import 'booking_detail_screen.dart';
import 'login_screen.dart';
import 'payment_screen.dart';
import 'reports_screen.dart';
import 'residents_screen.dart';
import 'room_detail_screen.dart';

class MainShell extends StatefulWidget {
  final Map<String, dynamic> user;
  const MainShell({super.key, required this.user});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _navIndex = 0;
  late Map<String, dynamic> _user;
  String _activeRoom = 'Belum ada kamar aktif';
  Map<String, dynamic>? _activeBooking;
  Map<String, dynamic> _stats = {};
  List<dynamic> _rooms = [];
  List<dynamic> _announcements = [];
  List<dynamic> _bookings = [];
  List<dynamic> _reports = [];
  List<dynamic> _residents = [];
  final Set<int> _favoriteRoomIds = {};
  final Map<int, Uint8List> _roomLocalImageBytes = {};
  final ImagePicker _picker = ImagePicker();
  bool _loading = true;

  String _searchQuery = '';
  String _selectedFloor = 'Semua lantai';
  String _selectedChip = 'Semua';
  String _adminBookingFilter = 'Semua';

  bool _darkMode = false;
  bool _notifEnabled = true;

  bool get _isAdmin => (_user['role']?.toString() ?? '') == 'admin';

  @override
  void initState() {
    super.initState();
    _user = Map<String, dynamic>.from(widget.user);
    _refreshAll();
  }

  Future<void> _refreshAll() async {
    setState(() => _loading = true);
    try {
      final roomsRes = await ApiService.getRooms();
      final annRes = await ApiService.getAnnouncements();
      final bookingsRes = await ApiService.getBookings();
      final reportsRes = await ApiService.getReports();
      final meRes = await ApiService.getMe();
      final statsRes = await ApiService.getStats();

      List<dynamic> residentsRes = [];
      if (_isAdmin) {
        try {
          residentsRes = await ApiService.getResidents();
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _rooms = roomsRes;
        _announcements = annRes;
        _bookings = bookingsRes;
        _reports = reportsRes;

        if (meRes['user'] is Map) {
          _user = Map<String, dynamic>.from(meRes['user'] as Map);
        }
        if (meRes['active_room'] != null) {
          _activeRoom = meRes['active_room'].toString();
        }
        if (meRes['active_booking'] is Map) {
          _activeBooking = Map<String, dynamic>.from(meRes['active_booking'] as Map);
        } else {
          _activeBooking = null;
        }
        if (statsRes['data'] is Map) {
          _stats = Map<String, dynamic>.from(statsRes['data'] as Map);
        }
        if (_isAdmin) {
          _residents = residentsRes;
        }
      });
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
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

  Future<Map<String, dynamic>?> _pickImageData({
    void Function(Uint8List bytes, String fileName)? onPickedPreview,
  }) async {
    try {
      final XFile? picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
        maxWidth: double.infinity,
      );
      if (picked == null) return null;
      final bytes = await picked.readAsBytes();
      final ext = picked.name.split('.').last.toLowerCase();
      final mimeExt = (ext == 'jpg' || ext == 'jpeg' || ext == 'png' || ext == 'webp') ? ext : 'png';
      if (onPickedPreview != null) {
        onPickedPreview(bytes, picked.name);
      }
      return {
        'bytes': bytes,
        'base64': 'data:image/$mimeExt;base64,${base64Encode(bytes)}',
      };
    } catch (e) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih gambar: $e')),
      );
      return null;
    }
  }

  Future<void> _changeExistingRoomImage(Map<String, dynamic> room) async {
    final roomId = int.tryParse(room['id']?.toString() ?? '0') ?? 0;
    final pickedData = await _pickImageData();
    if (pickedData == null || roomId == 0) return;

    final bytes = pickedData['bytes'] as Uint8List;
    final b64 = pickedData['base64'].toString();

    final res = await ApiService.updateRoomImage(roomId, b64);
    if (!mounted) return;

    final ok = res['status'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok ? AppColors.successText : AppColors.dangerText,
        content: Text(res['message']?.toString() ?? (ok ? 'Foto kamar diperbarui' : 'Gagal memperbarui foto')),
      ),
    );

    if (ok) {
      setState(() {
        _roomLocalImageBytes[roomId] = bytes;
        if (res['data'] is Map) {
          final updatedRoom = Map<String, dynamic>.from(res['data'] as Map);
          _rooms = _rooms.map((r) {
            if (r is Map && r['id'].toString() == roomId.toString()) {
              return updatedRoom;
            }
            return r;
          }).toList();
        }
      });
    }
  }

  Future<void> _openReportsPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportsScreen(
          isAdmin: _isAdmin,
          defaultRoom: _activeRoom,
        ),
      ),
    );
    _refreshAll();
  }

  Future<void> _openResidentsPage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ResidentsScreen()),
    );
    _refreshAll();
  }

  void _openAddRoomDialog() {
    final numCtrl = TextEditingController();
    final floorCtrl = TextEditingController(text: '1');
    final buildingCtrl = TextEditingController(text: 'Gedung A');
    final capCtrl = TextEditingController(text: '2');
    final priceCtrl = TextEditingController(text: '250000');
    final descCtrl = TextEditingController(text: 'Kamar nyaman dengan pencahayaan alami.');
    String gender = 'Putri';
    Uint8List? previewBytes;
    String? previewName;
    String? pickedBase64;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          backgroundColor: AppColors.cardWhite,
          title: const Text('Tambah Unit Kamar Baru', style: TextStyle(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: numCtrl, decoration: const InputDecoration(labelText: 'Nomor Kamar (mis: C-101)')),
                TextField(controller: buildingCtrl, decoration: const InputDecoration(labelText: 'Gedung')),
                TextField(controller: floorCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Lantai')),
                DropdownButtonFormField<String>(
                  value: gender,
                  decoration: const InputDecoration(labelText: 'Kategori Penghuni'),
                  items: ['Putri', 'Putra'].map((g) => DropdownMenuItem(value: g, child: Text('Khusus $g'))).toList(),
                  onChanged: (v) => setModalState(() => gender = v ?? 'Putri'),
                ),
                TextField(controller: capCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Kapasitas (orang)')),
                TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Harga Sewa / Bulan')),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Deskripsi')),
                const SizedBox(height: 12),
                if (previewBytes != null) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      previewBytes!,
                      width: double.infinity,
                      height: 130,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    previewName ?? 'foto_kamar.png',
                    style: const TextStyle(fontSize: 11, color: AppColors.successText, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                ],
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final pickedData = await _pickImageData(
                        onPickedPreview: (bytes, name) {
                          setModalState(() {
                            previewBytes = bytes;
                            previewName = name;
                          });
                        },
                      );
                      if (pickedData != null) {
                        setModalState(() => pickedBase64 = pickedData['base64'].toString());
                      }
                    },
                    icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                    label: Text(previewBytes == null ? 'Upload Foto Kamar (Opsional)' : 'Ganti Foto Kamar'),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
              onPressed: () async {
                Navigator.pop(ctx);
                final payload = <String, dynamic>{
                  'room_number': numCtrl.text.trim(),
                  'building': buildingCtrl.text.trim(),
                  'floor': int.tryParse(floorCtrl.text) ?? 1,
                  'gender_type': gender,
                  'capacity': int.tryParse(capCtrl.text) ?? 2,
                  'price_per_month': int.tryParse(priceCtrl.text) ?? 250000,
                  'description': descCtrl.text.trim(),
                };
                if (pickedBase64 != null) {
                  payload['image_base64'] = pickedBase64;
                }
                final res = await ApiService.createRoom(payload);
                if (!mounted) return;
                if (res['status'] == true && res['data'] is Map && previewBytes != null) {
                  final createdId = int.tryParse(res['data']['id']?.toString() ?? '0') ?? 0;
                  if (createdId > 0) {
                    _roomLocalImageBytes[createdId] = previewBytes!;
                  }
                }
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    backgroundColor: res['status'] == true ? AppColors.successText : AppColors.dangerText,
                    content: Text(res['message']?.toString() ?? 'Kamar ditambahkan'),
                  ),
                );
                _refreshAll();
              },
              child: const Text('Simpan Unit'),
            ),
          ],
        ),
      ),
    );
  }

  void _openAddAnnouncementDialog() {
    final titleCtrl = TextEditingController();
    final catCtrl = TextEditingController(text: 'Pengumuman');
    final contentCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardWhite,
        title: const Text('Publikasi Pengumuman', style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Judul Pengumuman')),
            const SizedBox(height: 8),
            TextField(controller: catCtrl, decoration: const InputDecoration(labelText: 'Kategori (Info / Pembayaran / Tata Tertib)')),
            const SizedBox(height: 8),
            TextField(controller: contentCtrl, maxLines: 3, decoration: const InputDecoration(labelText: 'Isi Pengumuman')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ApiService.createAnnouncement(
                title: titleCtrl.text.trim(),
                category: catCtrl.text.trim(),
                content: contentCtrl.text.trim(),
              );
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(res['message']?.toString() ?? 'Pengumuman diterbitkan')),
              );
              _refreshAll();
            },
            child: const Text('Publikasikan'),
          ),
        ],
      ),
    );
  }

  Widget _genderBadge(String genderType) {
    final safeGender = genderType.isEmpty ? 'Putri' : genderType;
    final isPutra = safeGender.toLowerCase() == 'putra';
    final bg = isPutra ? const Color(0xFFDBEAFE) : const Color(0xFFFCE7F3);
    final fg = isPutra ? const Color(0xFF1D4ED8) : const Color(0xFFBE185D);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: fg.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isPutra ? Icons.male_rounded : Icons.female_rounded, size: 12, color: fg),
          const SizedBox(width: 3),
          Text(
            'KHUSUS ${safeGender.toUpperCase()}',
            style: TextStyle(fontSize: 9.8, fontWeight: FontWeight.w800, color: fg),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pendingActionCount = _bookings.where((b) {
      if (b is! Map) return false;
      final payStatus = b['payment_status']?.toString() ?? '';
      final status = b['status']?.toString() ?? '';
      return payStatus == 'menunggu_verifikasi' || (status == 'pending' && payStatus == 'lunas');
    }).length;

    return Scaffold(
      backgroundColor: AppColors.bgCream,
      body: SafeArea(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: double.infinity),
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppColors.primaryNavy))
                : IndexedStack(
                    index: _navIndex,
                    children: [
                      _buildBerandaTab(),
                      _buildKamarTab(),
                      _buildStatusBookingTab(),
                      _buildProfilTab(),
                    ],
                  ),
          ),
        ),
      ),
      bottomNavigationBar: Center(
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(maxWidth: double.infinity),
          decoration: const BoxDecoration(
            color: AppColors.cardWhite,
            border: Border(top: BorderSide(color: AppColors.borderLight)),
          ),
          child: BottomNavigationBar(
            currentIndex: _navIndex,
            onTap: (i) => setState(() => _navIndex = i),
            type: BottomNavigationBarType.fixed,
            backgroundColor: AppColors.cardWhite,
            selectedItemColor: AppColors.primaryNavy,
            unselectedItemColor: AppColors.textSecondary,
            selectedFontSize: 11.5,
            unselectedFontSize: 11.5,
            items: [
              BottomNavigationBarItem(
                icon: const Icon(Icons.dashboard_outlined),
                activeIcon: const Icon(Icons.dashboard),
                label: _isAdmin ? 'Dashboard' : 'Beranda',
              ),
              BottomNavigationBarItem(
                icon: const Icon(Icons.meeting_room_outlined),
                activeIcon: const Icon(Icons.meeting_room),
                label: _isAdmin ? 'Unit Kamar' : 'Booking',
              ),
              BottomNavigationBarItem(
                icon: (_isAdmin && pendingActionCount > 0)
                    ? Badge(
                        label: Text('$pendingActionCount'),
                        child: const Icon(Icons.fact_check_outlined),
                      )
                    : const Icon(Icons.fact_check_outlined),
                activeIcon: const Icon(Icons.fact_check),
                label: _isAdmin ? 'Verifikasi' : 'Status Booking',
              ),
              BottomNavigationBarItem(
                icon: const Icon(Icons.admin_panel_settings_outlined),
                activeIcon: const Icon(Icons.admin_panel_settings),
                label: _isAdmin ? 'Manajemen' : 'Profil',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBerandaTab() {
    final openReportsCount = _reports.where((r) => r is Map && (r['status']?.toString() ?? '') != 'selesai').length;
    final pendingBookingsCount = _bookings.where((b) {
      if (b is! Map) return false;
      final payStatus = b['payment_status']?.toString() ?? '';
      final status = b['status']?.toString() ?? '';
      return payStatus == 'menunggu_verifikasi' || (status == 'pending' && payStatus == 'lunas');
    }).length;

    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'SI-RUSUNAWA',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.accentGoldDark),
                      ),
                      if (_isAdmin) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primaryNavy,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text('ADMINISTRATOR', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _isAdmin ? 'Dashboard Pengelola' : 'Halo, ${_user['name'] ?? 'Mahasiswa'}!',
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () => setState(() => _navIndex = 2),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: (_isAdmin && pendingBookingsCount > 0)
                      ? Badge(
                          label: Text('$pendingBookingsCount'),
                          child: const Icon(Icons.notifications_none_rounded, size: 22, color: AppColors.primaryNavy),
                        )
                      : const Icon(Icons.notifications_none_rounded, size: 22, color: AppColors.primaryNavy),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          if (_isAdmin) ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryNavy, Color(0xFF2B5282)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Pusat Kendali Operasional',
                        style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('2026', style: TextStyle(color: AppColors.accentGold, fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pantau okupansi unit kamar, verifikasi transaksi pembayaran, dan kelola penghuni asrama secara terpadu.',
                    style: TextStyle(color: Colors.white70, fontSize: 12.5, height: 1.35),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.accentGold,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => setState(() => _navIndex = 2),
                          icon: const Icon(Icons.verified_outlined, size: 17),
                          label: Text(
                            'Verifikasi ($pendingBookingsCount)',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Colors.white54),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _openResidentsPage,
                          icon: const Icon(Icons.people_outline, size: 17),
                          label: Text(
                            'Penghuni (${_residents.length})',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            const Text('Ringkasan Kinerja Asrama', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _adminMetricCard(
                    title: 'Unit Tersedia',
                    value: '${_stats['available_rooms'] ?? 0} / ${_stats['total_rooms'] ?? 0}',
                    subtitle: 'Siap dihuni',
                    icon: Icons.meeting_room_outlined,
                    iconColor: AppColors.successText,
                    onTap: () => setState(() => _navIndex = 1),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _adminMetricCard(
                    title: 'Antrean Verifikasi',
                    value: '$pendingBookingsCount',
                    subtitle: 'Bayar & ACC Kamar',
                    icon: Icons.pending_actions_outlined,
                    iconColor: AppColors.accentGoldDark,
                    onTap: () => setState(() => _navIndex = 2),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _adminMetricCard(
                    title: 'Penghuni Aktif',
                    value: '${_stats['active_residents'] ?? 0}',
                    subtitle: 'Terdaftar & Check-In',
                    icon: Icons.groups_outlined,
                    iconColor: AppColors.primaryNavy,
                    onTap: _openResidentsPage,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _adminMetricCard(
                    title: 'Laporan Fasilitas',
                    value: '$openReportsCount',
                    subtitle: 'Perlu tindak lanjut',
                    icon: Icons.build_circle_outlined,
                    iconColor: AppColors.dangerText,
                    onTap: _openReportsPage,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            const Text('Menu Operasional Pengelola', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                children: [
                  _adminMenuTile(
                    icon: Icons.add_home_work_outlined,
                    title: 'Tambah Unit Kamar & Foto',
                    subtitle: 'Daftarkan kamar Putra / Putri + upload foto kamar',
                    onTap: _openAddRoomDialog,
                  ),
                  const Divider(height: 1, color: AppColors.borderLight),
                  _adminMenuTile(
                    icon: Icons.people_alt_outlined,
                    title: 'Manajemen Akun Mahasiswa',
                    subtitle: 'Lihat daftar penghuni terdaftar & kelola akun (${_residents.length} akun)',
                    onTap: _openResidentsPage,
                  ),
                  const Divider(height: 1, color: AppColors.borderLight),
                  _adminMenuTile(
                    icon: Icons.build_outlined,
                    title: 'Tindak Lanjut Laporan Kerusakan',
                    subtitle: 'Kelola keluhan fasilitas kamar ($openReportsCount belum selesai)',
                    onTap: _openReportsPage,
                  ),
                  const Divider(height: 1, color: AppColors.borderLight),
                  _adminMenuTile(
                    icon: Icons.campaign_outlined,
                    title: 'Terbitkan Pengumuman Asrama',
                    subtitle: 'Kirim informasi jadwal & tata tertib ke semua penghuni',
                    onTap: _openAddAnnouncementDialog,
                  ),
                ],
              ),
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryNavy, Color(0xFF2B5282)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Nyaman tinggal, fokus belajar',
                    style: TextStyle(color: Colors.white, fontSize: 17.5, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Booking kamar, kelola jadwal Check-In & Check-Out, dan pantau status hunian dalam satu aplikasi.',
                    style: TextStyle(color: Colors.white, fontSize: 12.5, height: 1.35),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accentGold,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () => setState(() => _navIndex = _activeBooking != null ? 2 : 1),
                    child: Text(
                      _activeBooking != null ? 'Lihat Status Booking Saya' : 'Cari Kamar Tersedia',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                    ),
                  ),
                ],
              ),
            ),

            if (_activeBooking != null) ...[
              const SizedBox(height: 16),
              GestureDetector(
                onTap: () async {
                  final changed = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BookingDetailScreen(
                        booking: _activeBooking!,
                        isAdmin: _isAdmin,
                      ),
                    ),
                  );
                  if (changed == true) _refreshAll();
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardWhite,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.accentGold, width: 1.3),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'HUNIAN AKTIF • KAMAR ${_activeBooking?['room']?['room_number'] ?? '-'}',
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.accentGoldDark),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: AppColors.successBg, borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              (_activeBooking!['status']?.toString() ?? '').toUpperCase().replaceAll('_', ' '),
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.successText),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('JADWAL CHECK-IN', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                Text(_activeBooking!['check_in_date']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('JADWAL CHECK-OUT', style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                                Text(_activeBooking!['check_out_date']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: AppColors.primaryNavy),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 20),
            const Text(
              'Layanan Cepat Penghuni',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _quickAction(Icons.bed_outlined, 'Booking', () => setState(() => _navIndex = 1)),
                _quickAction(Icons.build_outlined, 'Laporan', _openReportsPage),
                _quickAction(Icons.qr_code_scanner, 'Check-In/Out', () => setState(() => _navIndex = 2)),
                _quickAction(Icons.credit_card_outlined, 'Bayar', () => setState(() => _navIndex = 2)),
              ],
            ),
          ],

          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Pengumuman Terbaru', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              if (_isAdmin)
                TextButton(
                  onPressed: _openAddAnnouncementDialog,
                  child: const Text('+ Tambah', style: TextStyle(color: AppColors.accentGoldDark, fontWeight: FontWeight.bold)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          ..._announcements.map((a) {
            if (a is! Map) return const SizedBox.shrink();
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.cardWarm,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          a['category']?.toString() ?? 'Info',
                          style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: AppColors.accentGoldDark),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          a['title']?.toString() ?? '',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(a['content']?.toString() ?? '', style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _adminMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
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
                Icon(icon, color: iconColor, size: 22),
                const Icon(Icons.arrow_outward_rounded, size: 15, color: AppColors.textSecondary),
              ],
            ),
            const SizedBox(height: 10),
            Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: AppColors.primaryNavy)),
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textPrimary)),
            Text(subtitle, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }

  Widget _adminMenuTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: AppColors.bgCream,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.primaryNavy, size: 20),
      ),
      title: Text(title, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
    );
  }

  Widget _quickAction(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 78,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.cardWhite,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          children: [
            Icon(icon, color: AppColors.primaryNavy, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKamarTab() {
    final filteredRooms = _rooms.where((r) {
      if (r is! Map) return false;
      final numStr = (r['room_number']?.toString() ?? '').toLowerCase();
      final floorVal = int.tryParse(r['floor']?.toString() ?? '0') ?? 0;
      final statusVal = r['status']?.toString() ?? '';
      final genderVal = r['gender_type']?.toString() ?? '';
      final idVal = int.tryParse(r['id']?.toString() ?? '0') ?? 0;

      if (_searchQuery.isNotEmpty && !numStr.contains(_searchQuery.toLowerCase())) return false;
      if (_selectedFloor == 'Lantai 1' && floorVal != 1) return false;
      if (_selectedFloor == 'Lantai 2' && floorVal != 2) return false;
      if (_selectedChip == 'Tersedia' && statusVal != 'tersedia') return false;
      if (_selectedChip == 'Putri' && genderVal != 'Putri') return false;
      if (_selectedChip == 'Putra' && genderVal != 'Putra') return false;
      if (_selectedChip == 'Favorit' && !_favoriteRoomIds.contains(idVal)) return false;
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _isAdmin ? 'Manajemen Unit Kamar' : 'Booking Kamar',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
            ),
            if (_isAdmin)
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
                onPressed: _openAddRoomDialog,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Unit Baru'),
              ),
          ],
        ),
        if (!_isAdmin && _activeBooking != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.warningBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.accentGold),
            ),
            child: Row(
              children: [
                const Icon(Icons.lock_person_outlined, color: AppColors.warningText, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Anda sedang memiliki booking aktif di Kamar ${_activeBooking?['room']?['room_number'] ?? '-'}. Satu akun dibatasi 1 booking aktif.',
                    style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        TextField(
          onChanged: (val) => setState(() => _searchQuery = val),
          decoration: InputDecoration(
            hintText: 'Cari nomor kamar (mis: A-101)...',
            prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
            filled: true,
            fillColor: AppColors.cardWhite,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.borderLight)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.borderLight)),
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _selectedFloor,
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.cardWhite,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.borderLight)),
          ),
          items: ['Semua lantai', 'Lantai 1', 'Lantai 2']
              .map((f) => DropdownMenuItem(value: f, child: Text(f, style: const TextStyle(fontSize: 13))))
              .toList(),
          onChanged: (v) => setState(() => _selectedFloor = v ?? 'Semua lantai'),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: (_isAdmin ? ['Semua', 'Tersedia', 'Putri', 'Putra'] : ['Semua', 'Tersedia', 'Putri', 'Putra', 'Favorit']).map((chip) {
              final selected = _selectedChip == chip;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(chip),
                  selected: selected,
                  selectedColor: AppColors.primaryNavy,
                  backgroundColor: AppColors.cardWhite,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                  onSelected: (_) => setState(() => _selectedChip = chip),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),
        ...filteredRooms.map((r) {
          final room = Map<String, dynamic>.from(r as Map);
          final available = (room['status']?.toString() ?? '') == 'tersedia';
          final roomId = int.tryParse(room['id']?.toString() ?? '0') ?? 0;
          final isFav = _favoriteRoomIds.contains(roomId);
          final genderType = room['gender_type']?.toString() ?? 'Putri';
          final roomNumStr = room['room_number']?.toString() ?? '-';
          final imageUrl = room['image_url']?.toString();
          final localBytes = _roomLocalImageBytes[roomId];

          return GestureDetector(
            onTap: () async {
              final changed = await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => RoomDetailScreen(
                    room: room,
                    isAdmin: _isAdmin,
                    activeBooking: _activeBooking,
                  ),
                ),
              );
              if (changed == true) _refreshAll();
            },
            child: Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Row(
                children: [
                  Stack(
                    children: [
                      RoomImage(
                        roomNumber: roomNumStr,
                        imageUrl: imageUrl,
                        memoryBytes: localBytes,
                        width: 82,
                        height: 86,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      if (_isAdmin)
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: GestureDetector(
                            onTap: () => _changeExistingRoomImage(room),
                            child: Container(
                              padding: const EdgeInsets.all(5),
                              decoration: BoxDecoration(
                                color: Colors.black.withOpacity(0.65),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 13),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kamar $roomNumStr',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: AppColors.textPrimary),
                        ),
                        const SizedBox(height: 3),
                        _genderBadge(genderType),
                        const SizedBox(height: 5),
                        Text(
                          '${room['building'] ?? 'Gedung A'} • Lantai ${room['floor'] ?? 1} • ${room['capacity'] ?? 2} org',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_formatRp(room['price_per_month'])}/bulan',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AppColors.accentGoldDark),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: available ? AppColors.successBg : AppColors.dangerBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          available ? 'Tersedia' : 'Penuh',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: available ? AppColors.successText : AppColors.dangerText,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (_isAdmin) ...[
                        GestureDetector(
                          onTap: () => _changeExistingRoomImage(room),
                          child: const Text(
                            'Ganti Foto',
                            style: TextStyle(fontSize: 11, color: AppColors.accentGoldDark, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 4),
                        GestureDetector(
                          onTap: () async {
                            final res = await ApiService.toggleRoomStatus(roomId);
                            if (!mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(res['message']?.toString() ?? 'Status diubah')),
                            );
                            _refreshAll();
                          },
                          child: const Text(
                            'Ubah Status',
                            style: TextStyle(fontSize: 11.5, color: AppColors.primaryNavy, fontWeight: FontWeight.bold, decoration: TextDecoration.underline),
                          ),
                        ),
                      ] else
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isFav) {
                                _favoriteRoomIds.remove(roomId);
                              } else {
                                _favoriteRoomIds.add(roomId);
                              }
                            });
                          },
                          child: Icon(
                            isFav ? Icons.favorite : Icons.favorite_border,
                            color: isFav ? Colors.red : AppColors.textSecondary,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildStatusBookingTab() {
    final openReportsCount = _reports.where((r) => r is Map && (r['status']?.toString() ?? '') != 'selesai').length;

    final displayedBookings = _bookings.where((b) {
      if (b is! Map) return false;
      if (!_isAdmin) return true;
      final status = b['status']?.toString() ?? '';
      final payStatus = b['payment_status']?.toString() ?? '';

      if (_adminBookingFilter == 'Perlu Verifikasi') {
        return payStatus == 'menunggu_verifikasi' || (status == 'pending' && payStatus == 'lunas');
      }
      if (_adminBookingFilter == 'Aktif') {
        return status == 'disetujui' || status == 'checked_in';
      }
      if (_adminBookingFilter == 'Selesai') {
        return status == 'checked_out' || status == 'ditolak';
      }
      return true;
    }).toList();

    return RefreshIndicator(
      onRefresh: _refreshAll,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isAdmin ? 'Verifikasi & Persetujuan' : 'Status Booking Saya',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Ketuk kartu untuk membuka detail, bukti transaksi & timeline',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: AppColors.primaryNavy),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                onPressed: _openReportsPage,
                icon: const Icon(Icons.build_outlined, size: 16, color: AppColors.primaryNavy),
                label: Text(
                  'Laporan ($openReportsCount)',
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.primaryNavy),
                ),
              ),
            ],
          ),

          if (_isAdmin) ...[
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['Semua', 'Perlu Verifikasi', 'Aktif', 'Selesai'].map((chip) {
                  final selected = _adminBookingFilter == chip;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(chip),
                      selected: selected,
                      selectedColor: AppColors.primaryNavy,
                      backgroundColor: AppColors.cardWhite,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                      onSelected: (_) => setState(() => _adminBookingFilter = chip),
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          const SizedBox(height: 14),

          if (displayedBookings.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.cardWhite,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: const Column(
                children: [
                  Icon(Icons.assignment_turned_in_outlined, size: 42, color: AppColors.textSecondary),
                  SizedBox(height: 8),
                  Text(
                    'Tidak ada data booking pada kategori ini.',
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            ),

          ...displayedBookings.map((b) {
            final item = Map<String, dynamic>.from(b as Map);
            final room = item['room'] is Map ? Map<String, dynamic>.from(item['room'] as Map) : null;
            final user = item['user'] is Map ? Map<String, dynamic>.from(item['user'] as Map) : null;
            final status = item['status']?.toString() ?? 'pending';
            final payStatus = item['payment_status']?.toString() ?? 'belum_bayar';
            final paid = payStatus == 'lunas';
            final waitingPayVerify = payStatus == 'menunggu_verifikasi';
            final bookingId = int.tryParse(item['id']?.toString() ?? '1') ?? 1;
            final invCode = 'INV-RSN-2026-${bookingId.toString().padLeft(4, '0')}';

            final totalPriceNum = (item['total_price'] is num)
                ? (item['total_price'] as num).toInt()
                : (int.tryParse(item['total_price']?.toString() ?? '0') ?? 0);
            final depositNum = (item['deposit_amount'] is num)
                ? (item['deposit_amount'] as num).toInt()
                : (int.tryParse(item['deposit_amount']?.toString() ?? '200000') ?? 200000);

            String badgeLabel;
            Color badgeBg;
            Color badgeText;

            if (status == 'ditolak') {
              badgeLabel = 'DITOLAK ADMIN';
              badgeBg = AppColors.dangerBg;
              badgeText = AppColors.dangerText;
            } else if (status == 'checked_out') {
              badgeLabel = 'SELESAI • CHECKED-OUT';
              badgeBg = const Color(0xFFE5E7EB);
              badgeText = const Color(0xFF374151);
            } else if (payStatus == 'belum_bayar') {
              badgeLabel = 'MENUNGGU PEMBAYARAN';
              badgeBg = AppColors.warningBg;
              badgeText = AppColors.warningText;
            } else if (waitingPayVerify) {
              badgeLabel = 'VERIFIKASI BAYAR ADMIN';
              badgeBg = const Color(0xFFFEF3C7);
              badgeText = const Color(0xFFB45309);
            } else if (status == 'pending') {
              badgeLabel = 'LUNAS • MENUNGGU ACC KAMAR';
              badgeBg = const Color(0xFFDBEAFE);
              badgeText = const Color(0xFF1D4ED8);
            } else if (status == 'disetujui') {
              badgeLabel = 'SIAP CHECK-IN';
              badgeBg = AppColors.successBg;
              badgeText = AppColors.successText;
            } else {
              badgeLabel = 'AKTIF • SUDAH CHECK-IN';
              badgeBg = AppColors.successBg;
              badgeText = AppColors.successText;
            }

            return GestureDetector(
              onTap: () async {
                final changed = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => BookingDetailScreen(
                      booking: item,
                      isAdmin: _isAdmin,
                    ),
                  ),
                );
                if (changed == true) _refreshAll();
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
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
                          invCode,
                          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            badgeLabel,
                            style: TextStyle(fontSize: 9.8, fontWeight: FontWeight.bold, color: badgeText),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Kamar ${room?['room_number'] ?? '-'} • ${room?['building'] ?? 'Gedung A'} (${item['duration_months'] ?? 1} bulan)',
                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.primaryNavy),
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, color: AppColors.primaryNavy),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Penghuni: ${user?['name'] ?? _user['name'] ?? '-'} (NIM: ${user?['nim'] ?? _user['nim'] ?? '-'})',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                        if (room?['gender_type'] != null)
                          _genderBadge(room!['gender_type'].toString()),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.bgCream,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('JADWAL CHECK-IN', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                                const SizedBox(height: 2),
                                Text(item['check_in_date']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.primaryNavy)),
                              ],
                            ),
                          ),
                          const Icon(Icons.arrow_forward_rounded, size: 18, color: AppColors.accentGold),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('JADWAL CHECK-OUT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.textSecondary)),
                                const SizedBox(height: 2),
                                Text(item['check_out_date']?.toString() ?? '-', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.dangerText)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Total: ${_formatRp(totalPriceNum + depositNum)}',
                          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                        ),
                        Text(
                          paid
                              ? 'LUNAS'
                              : (waitingPayVerify ? 'MENUNGGU KONFIRMASI ADMIN' : 'BELUM BAYAR'),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: paid
                                ? AppColors.successText
                                : (waitingPayVerify ? const Color(0xFFB45309) : AppColors.dangerText),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            item['payment_method'] != null
                                ? 'Metode: ${item['payment_method']}'
                                : 'Metode: Belum dipilih',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                          ),
                        ),
                        const Text(
                          'Lihat Detail >',
                          style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: AppColors.accentGoldDark),
                        ),
                      ],
                    ),

                    if (payStatus == 'belum_bayar' && !_isAdmin && room != null && status != 'ditolak' && status != 'checked_out') ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        height: 38,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.accentGold),
                          onPressed: () async {
                            final ok = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PaymentScreen(booking: item, room: room),
                              ),
                            );
                            if (ok == true) _refreshAll();
                          },
                          icon: const Icon(Icons.payment, size: 16),
                          label: const Text('Bayar Sekarang', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],

                    if (_isAdmin && waitingPayVerify) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: AppColors.successText),
                              onPressed: () async {
                                final res = await ApiService.verifyPayment(bookingId, 'approve');
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message']?.toString() ?? 'Diverifikasi')));
                                _refreshAll();
                              },
                              icon: const Icon(Icons.check_circle_outline, size: 16),
                              label: const Text('Konfirmasi Lunas', style: TextStyle(fontSize: 11.5)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.dangerText)),
                            onPressed: () async {
                              final res = await ApiService.verifyPayment(bookingId, 'reject');
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message']?.toString() ?? 'Ditolak')));
                              _refreshAll();
                            },
                            child: const Text('Tolak Bukti', style: TextStyle(fontSize: 11.5, color: AppColors.dangerText)),
                          ),
                        ],
                      ),
                    ],

                    if (_isAdmin && status == 'pending' && paid) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
                              onPressed: () async {
                                final res = await ApiService.updateBookingStatus(bookingId, 'disetujui');
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message']?.toString() ?? 'Disetujui')));
                                _refreshAll();
                              },
                              child: const Text('Setujui Booking Kamar', style: TextStyle(fontSize: 12)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(side: const BorderSide(color: AppColors.dangerText)),
                              onPressed: () async {
                                await ApiService.updateBookingStatus(bookingId, 'ditolak');
                                _refreshAll();
                              },
                              child: const Text('Tolak', style: TextStyle(fontSize: 12, color: AppColors.dangerText)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildProfilTab() {
    final name = _user['name']?.toString() ?? 'Pengguna';
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'U';
    final openReportsCount = _reports.where((r) => r is Map && (r['status']?.toString() ?? '') != 'selesai').length;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const SizedBox(height: 10),
        Center(
          child: CircleAvatar(
            radius: 38,
            backgroundColor: AppColors.primaryNavy,
            child: _isAdmin
                ? const Icon(Icons.admin_panel_settings, size: 36, color: AppColors.accentGold)
                : Text(initial, style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.white)),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        ),
        Center(
          child: Text(
            _isAdmin
                ? 'Administrator Pengelola Rusunawa'
                : 'NIM ${_user['nim'] ?? '-'} • ${_user['jurusan'] ?? 'Mahasiswa'}',
            style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.cardWhite,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.borderLight),
          ),
          child: Column(
            children: [
              if (!_isAdmin) ...[
                _infoRow('Kamar Aktif', _activeRoom),
                const Divider(color: AppColors.borderLight),
              ],
              _infoRow('Peran Akun', _isAdmin ? 'Admin Pengelola' : 'Mahasiswa Penghuni'),
              const Divider(color: AppColors.borderLight),
              _infoRow('Email', _user['email']?.toString() ?? '-'),
              const Divider(color: AppColors.borderLight),
              _infoRow('Telepon', _user['phone']?.toString() ?? '-'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Material(
          color: AppColors.cardWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: AppColors.borderLight),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              children: [
                if (_isAdmin) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.people_alt_outlined, color: AppColors.primaryNavy),
                    title: Text(
                      'Manajemen Akun Penghuni (${_residents.length})',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openResidentsPage,
                  ),
                  const Divider(height: 1, color: AppColors.borderLight),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.add_home_work_outlined, color: AppColors.primaryNavy),
                    title: const Text(
                      'Tambah Unit Kamar & Foto',
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openAddRoomDialog,
                  ),
                  const Divider(height: 1, color: AppColors.borderLight),
                ],
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.build_circle_outlined, color: AppColors.primaryNavy),
                  title: Text(
                    _isAdmin ? 'Kelola Laporan Kerusakan ($openReportsCount)' : 'Laporan Kerusakan Fasilitas ($openReportsCount)',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openReportsPage,
                ),
                const Divider(height: 1, color: AppColors.borderLight),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Notifikasi Aplikasi', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  activeColor: AppColors.primaryNavy,
                  value: _notifEnabled,
                  onChanged: (v) => setState(() => _notifEnabled = v),
                ),
                const Divider(height: 1, color: AppColors.borderLight),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Mode Hemat Daya', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                  activeColor: AppColors.primaryNavy,
                  value: _darkMode,
                  onChanged: (v) => setState(() => _darkMode = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 46,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.primaryNavy),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _showEditProfileDialog,
            icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.primaryNavy),
            label: const Text('Edit Profil', style: TextStyle(color: AppColors.primaryNavy, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 46,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.primaryNavy),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: _showChangePasswordDialog,
            icon: const Icon(Icons.vpn_key_outlined, size: 18, color: AppColors.primaryNavy),
            label: const Text('Ganti Kata Sandi', style: TextStyle(color: AppColors.primaryNavy, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.dangerText,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () async {
              await ApiService.logout();
              if (!mounted) return;
              Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
            },
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Keluar Akun', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ],
    );
  }

  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13.5)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary, fontSize: 13.5)),
        ],
      ),
    );
  }

  void _showEditProfileDialog() {
    final nameCtrl = TextEditingController(text: _user['name']?.toString() ?? '');
    final jurusanCtrl = TextEditingController(text: _user['jurusan']?.toString() ?? '');
    final phoneCtrl = TextEditingController(text: _user['phone']?.toString() ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardWhite,
        title: const Text('Edit Profil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nama Lengkap')),
            TextField(controller: jurusanCtrl, decoration: const InputDecoration(labelText: 'Jurusan / Divisi')),
            TextField(controller: phoneCtrl, decoration: const InputDecoration(labelText: 'Telepon')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ApiService.updateProfile({
                'name': nameCtrl.text.trim(),
                'jurusan': jurusanCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
              });
              if (res['user'] is Map && mounted) {
                setState(() => _user = Map<String, dynamic>.from(res['user'] as Map));
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog() {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardWhite,
        title: const Text('Ganti Kata Sandi'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: oldCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Kata Sandi Lama')),
            TextField(controller: newCtrl, obscureText: true, decoration: const InputDecoration(labelText: 'Kata Sandi Baru')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primaryNavy),
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ApiService.changePassword(oldCtrl.text, newCtrl.text);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['message']?.toString() ?? 'Berhasil diubah')));
            },
            child: const Text('Ubah'),
          ),
        ],
      ),
    );
  }
}
