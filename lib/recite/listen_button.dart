import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../audio/recitation.dart';
import '../core/index.dart';

/// "Listen to the right ayah": plays one ayah by the reciter chosen in the
/// reader (from the phone when it was downloaded, else streamed), to hear
/// how it should sound right after seeing the mistake. Not shown when the
/// app has no recitation player (as in a test with none).
class ListenAyahButton extends StatelessWidget {
  const ListenAyahButton({super.key, required this.surah, required this.ayah});

  final int surah;
  final int ayah;

  @override
  Widget build(BuildContext context) {
    final RecitationProvider player;
    try {
      player = Provider.of<RecitationProvider>(context);
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    final mine = player.range == (surah, ayah, ayah);
    final busy = mine && (player.status == RecitationStatus.playing || player.status == RecitationStatus.loading);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          icon: Icon(busy ? Icons.stop_rounded : Icons.volume_up_rounded),
          label: Text(
            busy
                ? tr('إيقاف', 'Stop')
                : tr('استمع للآية الصحيحة', 'Listen to the right ayah'),
          ),
          onPressed: () {
            if (busy) {
              player.stop();
            } else {
              // From here the reader should not follow the audio.
              player.onPageChanged = null;
              player.playRange(surah, ayah, ayah);
            }
          },
        ),
        if (mine && player.status == RecitationStatus.error && player.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(player.error!, style: const TextStyle(color: Colors.red, fontSize: 12.5)),
          ),
      ],
    );
  }
}
