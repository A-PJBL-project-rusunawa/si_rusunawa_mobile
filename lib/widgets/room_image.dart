import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class RoomImage extends StatelessWidget {
  final String roomNumber;
  final String? imageUrl;
  final Uint8List? memoryBytes;
  final double? width;
  final double height;
  final BorderRadius? borderRadius;

  const RoomImage({
    super.key,
    required this.roomNumber,
    this.imageUrl,
    this.memoryBytes,
    this.width,
    this.height = 160,
    this.borderRadius,
  });

  Widget _buildDefaultRoomPhoto() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/images/kamar_rusunawa.png',
          width: width,
          height: height,
          fit: BoxFit.cover,
        ),
        Positioned(
          left: 6,
          bottom: 6,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.62),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              roomNumber,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final inputUrl = (imageUrl ?? '').trim();
    final rawUrl = inputUrl.contains('/storage/') && !inputUrl.contains('/api/storage/')
        ? inputUrl.replaceFirst('/storage/', '/api/storage/')
        : inputUrl;
    final hasNetworkUrl = rawUrl.startsWith('http://') || rawUrl.startsWith('https://');
    final hasAssetUrl = rawUrl.startsWith('assets/');

    Widget content;
    if (memoryBytes != null && memoryBytes!.isNotEmpty) {
      content = Image.memory(
        memoryBytes!,
        key: ValueKey('mem_${roomNumber}_${memoryBytes!.length}_${memoryBytes!.first}'),
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildDefaultRoomPhoto(),
      );
    } else if (hasAssetUrl) {
      content = Image.asset(
        rawUrl,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildDefaultRoomPhoto(),
      );
    } else if (hasNetworkUrl) {
      final sep = rawUrl.contains('?') ? '&' : '?';
      final cacheBustedUrl = '$rawUrl${sep}t=${rawUrl.hashCode}';
      content = Image.network(
        cacheBustedUrl,
        key: ValueKey(cacheBustedUrl),
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildDefaultRoomPhoto(),
      );
    } else {
      content = _buildDefaultRoomPhoto();
    }

    final sized = SizedBox(
      width: width,
      height: height,
      child: content,
    );

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: sized,
      );
    }
    return sized;
  }
}
