import 'package:flutter/material.dart';
import 'widgets/rusunawa_card_tile.dart';

/// Contoh penerapan RusunawaCardTile tanpa memicu assertion DecoratedBox + ListTile.
class RusunawaListTileFixExample extends StatelessWidget {
  const RusunawaListTileFixExample({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        RusunawaCardTile(
          leading: const Icon(Icons.meeting_room_outlined),
          title: const Text('Kamar Tipe A - Lantai 2'),
          subtitle: const Text('Tersedia • Tarif bulanan'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {},
        ),
        const SizedBox(height: 12),
        RusunawaCardTile(
          leading: const Icon(Icons.payments_outlined),
          title: const Text('Transfer Bank / VA'),
          subtitle: const Text('Konfirmasi otomatis'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {},
        ),
      ],
    );
  }
}
