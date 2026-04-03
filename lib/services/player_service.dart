import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'dart:math';
import 'backend_api.dart';
import 'listen_stats_service.dart';

enum PlayMode { sequence, shuffle }
enum DiscoverMode { normal, familiar, fresh }

class PlayerService {
  static final PlayerService instance = PlayerService._();

  final AudioPlayer player = AudioPlayer();
  final ValueNotifier<SongItem?> currentSong = ValueNotifier<SongItem?>(null);
  final ValueNotifier<List<SongItem>> playlist = ValueNotifier<List<SongItem>>(<SongItem>[]);
  final ValueNotifier<int> currentIndex = ValueNotifier<int>(-1);
  final ValueNotifier<PlayMode> playMode = ValueNotifier<PlayMode>(PlayMode.sequence);
  final ValueNotifier<DiscoverMode> discoverMode = ValueNotifier<DiscoverMode>(DiscoverMode.normal);
  static const _heardSongIdsKey = 'heard_song_ids';
  final Set<int> _heardSongIds = <int>{};
  bool _heardLoaded = false;
  Future<void> _switchChain = Future<void>.value();

  PlayerService._() {
    player.playingStream.listen((playing) {
      if (playing) {
        _startStatsTicker();
      } else {
        _stopStatsTicker();
      }
    });
  }
  Timer? _statsTicker;

  void _startStatsTicker() {
    _statsTicker ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (player.playing) {
        ListenStatsService.instance.addSeconds(1);
      }
    });
  }

  void _stopStatsTicker() {
    _statsTicker?.cancel();
    _statsTicker = null;
  }

  Future<void> playSong(SongItem song) async {
    await _ensureHeardLoaded();
    playlist.value = <SongItem>[song];
    currentIndex.value = 0;
    await _setAndPlay(song);
  }

  Future<void> playPlaylist(List<SongItem> songs, int index) async {
    await _ensureHeardLoaded();
    if (songs.isEmpty) return;
    final fixedIndex = index.clamp(0, songs.length - 1);
    playlist.value = List<SongItem>.from(songs);
    currentIndex.value = fixedIndex;
    await _setAndPlay(playlist.value[fixedIndex]);
  }

  Future<void> playNext() async {
    await _ensureHeardLoaded();
    final list = playlist.value;
    if (list.isEmpty) return;
    final allowed = _allowedIndexes(list);
    if (allowed.isEmpty) return;
    if (playMode.value == PlayMode.shuffle) {
      await _playRandomInternal(allowedIndexes: allowed);
      return;
    }
    final next = _nextAllowedIndex(allowed);
    if (next == null) return;
    currentIndex.value = next;
    await _setAndPlay(list[next]);
  }

  Future<void> playPrevious() async {
    await _ensureHeardLoaded();
    final list = playlist.value;
    if (list.isEmpty) return;
    final allowed = _allowedIndexes(list);
    if (allowed.isEmpty) return;
    final prev = _previousAllowedIndex(allowed);
    if (prev == null) return;
    currentIndex.value = prev;
    await _setAndPlay(list[prev]);
  }

  Future<void> playRandom() async {
    playMode.value = PlayMode.shuffle;
  }

  Future<void> playSequence() async {
    playMode.value = PlayMode.sequence;
  }

  Future<void> togglePlayMode() async {
    playMode.value = playMode.value == PlayMode.sequence ? PlayMode.shuffle : PlayMode.sequence;
  }

  Future<void> randomNextNow() async {
    await _ensureHeardLoaded();
    final list = playlist.value;
    if (list.isEmpty) return;
    final allowed = _allowedIndexes(list);
    await _playRandomInternal(allowedIndexes: allowed);
  }

  Future<void> _playRandomInternal({List<int>? allowedIndexes}) async {
    final list = playlist.value;
    final allowed = allowedIndexes ?? _allowedIndexes(list);
    if (allowed.isEmpty) return;
    if (allowed.length == 1) {
      final idx = allowed.first;
      currentIndex.value = idx;
      await _setAndPlay(list[idx]);
      return;
    }
    final r = Random();
    int idx = allowed.first;
    while (idx == currentIndex.value) {
      idx = allowed[r.nextInt(allowed.length)];
    }
    currentIndex.value = idx;
    await _setAndPlay(list[idx]);
  }

  bool get hasNext {
    final list = playlist.value;
    final allowed = _allowedIndexes(list);
    if (allowed.isEmpty) return false;
    if (playMode.value == PlayMode.shuffle) return allowed.length > 1;
    return _nextAllowedIndex(allowed) != null;
  }

  bool get hasPrevious {
    final list = playlist.value;
    final allowed = _allowedIndexes(list);
    if (allowed.isEmpty) return false;
    return _previousAllowedIndex(allowed) != null;
  }

  Future<void> setDiscoverMode(DiscoverMode mode) async {
    await _ensureHeardLoaded();
    discoverMode.value = mode;
  }

  Future<void> _setAndPlay(SongItem song) async {
    _switchChain = _switchChain.then((_) async {
      try {
        currentSong.value = song;
        await _markHeard(song.id);
        await player.setAudioSource(
          AudioSource.uri(
            Uri.parse(song.audioUrl),
            tag: MediaItem(
              id: song.id.toString(),
              title: song.title,
              artist: song.artist,
              album: song.album,
              artUri: song.coverUrl.isEmpty ? null : Uri.parse(song.coverUrl),
            ),
          ),
        );
        player.play();
      } catch (_) {}
    });
    await _switchChain;
  }

  List<int> _allowedIndexes(List<SongItem> list) {
    if (list.isEmpty) return const [];
    switch (discoverMode.value) {
      case DiscoverMode.normal:
        return List<int>.generate(list.length, (i) => i);
      case DiscoverMode.familiar:
        return List<int>.generate(list.length, (i) => i)
            .where((i) => _heardSongIds.contains(list[i].id))
            .toList();
      case DiscoverMode.fresh:
        return List<int>.generate(list.length, (i) => i)
            .where((i) => !_heardSongIds.contains(list[i].id))
            .toList();
    }
  }

  int? _nextAllowedIndex(List<int> allowed) {
    if (allowed.isEmpty) return null;
    for (final idx in allowed) {
      if (idx > currentIndex.value) return idx;
    }
    return null;
  }

  int? _previousAllowedIndex(List<int> allowed) {
    if (allowed.isEmpty) return null;
    for (var i = allowed.length - 1; i >= 0; i--) {
      if (allowed[i] < currentIndex.value) return allowed[i];
    }
    return null;
  }

  Future<void> _ensureHeardLoaded() async {
    if (_heardLoaded) return;
    _heardLoaded = true;
    try {
      final sp = await SharedPreferences.getInstance();
      final ids = sp.getStringList(_heardSongIdsKey) ?? const [];
      _heardSongIds
        ..clear()
        ..addAll(ids.map((e) => int.tryParse(e) ?? -1).where((e) => e > 0));
    } catch (_) {}
  }

  Future<void> _markHeard(int id) async {
    if (id <= 0) return;
    await _ensureHeardLoaded();
    if (_heardSongIds.contains(id)) return;
    _heardSongIds.add(id);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setStringList(
        _heardSongIdsKey,
        _heardSongIds.map((e) => e.toString()).toList(),
      );
    } catch (_) {}
  }
}
