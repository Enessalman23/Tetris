import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Sound, music and vibration. Does nothing until [init] has run, so tests
/// stay silent.
class Sfx {
  Sfx._();

  static final Map<String, AudioPlayer> _players = {};
  static AudioPlayer? _music;
  static bool enabled = true;
  static bool vibration = true;
  static bool _musicOn = true;
  static bool _foreground = true;

  static const List<String> _names = [
    'click',
    'drop',
    'match',
    'explode',
    'combo',
    'burn',
    'boom',
    'splash',
    'crack',
    'fizz',
    'rise',
    'win',
    'lose',
  ];

  static Future<void> init() async {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers)
            .build(),
      );
      for (final name in _names) {
        final player = AudioPlayer();
        await player.setPlayerMode(PlayerMode.lowLatency);
        await player.setReleaseMode(ReleaseMode.stop);
        await player.setSource(AssetSource('sfx/$name.wav'));
        _players[name] = player;
      }
      final music = AudioPlayer();
      await music.setReleaseMode(ReleaseMode.loop);
      await music.setVolume(0.35);
      await music.setSource(AssetSource('music/loop.wav'));
      _music = music;
      await _updateMusic();
    } catch (_) {
      // A device without working audio should still be able to play.
      _players.clear();
      _music = null;
    }
  }

  static set musicOn(bool value) {
    _musicOn = value;
    unawaited(_updateMusic());
  }

  /// Music stops while the app is in the background.
  static set foreground(bool value) {
    _foreground = value;
    unawaited(_updateMusic());
  }

  static Future<void> _updateMusic() async {
    try {
      if (_musicOn && _foreground) {
        await _music?.resume();
      } else {
        await _music?.pause();
      }
    } catch (_) {}
  }

  static void play(String name) {
    if (vibration) {
      if (name == 'explode') unawaited(HapticFeedback.mediumImpact());
      if (name == 'boom') unawaited(HapticFeedback.heavyImpact());
      if (name == 'drop') unawaited(HapticFeedback.selectionClick());
    }
    if (!enabled) return;
    final player = _players[name];
    if (player == null) return;
    unawaited(_restart(player));
  }

  static Future<void> _restart(AudioPlayer player) async {
    try {
      await player.stop();
      await player.resume();
    } catch (_) {}
  }
}
