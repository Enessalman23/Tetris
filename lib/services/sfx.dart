import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Sound and vibration. Does nothing until [init] has run, so tests stay silent.
class Sfx {
  Sfx._();

  static final Map<String, AudioPlayer> _players = {};
  static bool enabled = true;

  static Future<void> init() async {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
      for (final name in ['click', 'drop', 'match', 'explode', 'combo', 'burn', 'boom', 'splash', 'win', 'lose']) {
        final player = AudioPlayer();
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setSource(AssetSource('sfx/$name.wav'));
        _players[name] = player;
      }
    } catch (_) {
      // A device without working audio should still be able to play.
      _players.clear();
    }
  }

  static void play(String name) {
    if (!enabled) return;
    final player = _players[name];
    if (player == null) return;
    unawaited(_restart(player));
    if (name == 'explode') unawaited(HapticFeedback.mediumImpact());
    if (name == 'boom') unawaited(HapticFeedback.heavyImpact());
    if (name == 'drop') unawaited(HapticFeedback.selectionClick());
  }

  static Future<void> _restart(AudioPlayer player) async {
    try {
      await player.stop();
      await player.resume();
    } catch (_) {}
  }
}
