import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../services/backend_api.dart';
import '../services/player_service.dart';

class PlayerPage extends StatefulWidget {
  final SongItem? song;
  const PlayerPage({super.key, this.song});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _LyricLine {
  final Duration? time;
  final String text;
  const _LyricLine({required this.time, required this.text});
}

class _PlayerPageState extends State<PlayerPage> with SingleTickerProviderStateMixin {
  static const double _lineExtent = 44;
  final AudioPlayer _player = PlayerService.instance.player;
  final BackendApi _api = BackendApi();
  final ScrollController _lyricScroll = ScrollController();
  SongItem? _song;
  List<_LyricLine> _lines = const [];
  bool _loadingLyric = true;
  int _activeLine = 0;
  bool _draggingProgress = false;
  double? _dragMs;
  late final AnimationController _discController;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<Duration>? _positionSub;

  @override
  void initState() {
    super.initState();
    _discController = AnimationController(vsync: this, duration: const Duration(seconds: 12));
    _song = widget.song ?? PlayerService.instance.currentSong.value;
    if (widget.song != null) {
      PlayerService.instance.playSong(widget.song!);
    }
    if (_song != null) {
      _loadLyric(_song!);
    } else {
      _loadingLyric = false;
      _lines = const [_LyricLine(time: null, text: '请先从听歌页选择一首歌曲')];
    }
    PlayerService.instance.currentSong.addListener(_onSongChanged);
    _positionSub = _player.positionStream.listen(_onPositionChanged);
    _playingSub = _player.playingStream.listen((playing) {
      if (playing) {
        _discController.repeat();
      } else {
        _discController.stop();
      }
    });
  }

  void _onSongChanged() {
    final s = PlayerService.instance.currentSong.value;
    if (s == null || s.id == _song?.id) return;
    setState(() {
      _song = s;
      _loadingLyric = true;
      _lines = const [];
      _activeLine = 0;
    });
    _loadLyric(s);
  }

  List<_LyricLine> _parseLyric(String text) {
    final rows = text.split('\n').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    final reg = RegExp(r'^\[(\d{1,2}):(\d{1,2})(?:\.(\d{1,3}))?\](.*)$');
    final parsed = <_LyricLine>[];
    var hasTimestamp = false;
    for (final row in rows) {
      final m = reg.firstMatch(row);
      if (m == null) {
        parsed.add(_LyricLine(time: null, text: row));
        continue;
      }
      hasTimestamp = true;
      final mm = int.tryParse(m.group(1) ?? '0') ?? 0;
      final ss = int.tryParse(m.group(2) ?? '0') ?? 0;
      final msRaw = m.group(3) ?? '0';
      final ms = int.tryParse(msRaw.padRight(3, '0').substring(0, 3)) ?? 0;
      parsed.add(
        _LyricLine(
          time: Duration(minutes: mm, seconds: ss, milliseconds: ms),
          text: (m.group(4) ?? '').trim().isEmpty ? '...' : (m.group(4) ?? '').trim(),
        ),
      );
    }
    if (parsed.isEmpty) {
      return const [_LyricLine(time: null, text: '暂无歌词')];
    }
    if (hasTimestamp) {
      parsed.sort((a, b) => (a.time ?? Duration.zero).compareTo(b.time ?? Duration.zero));
      return parsed;
    }
    return parsed.map((e) => _LyricLine(time: null, text: e.text)).toList();
  }

  Future<void> _loadLyric(SongItem song) async {
    final text = await _api.getLyricText(song.lyricUrl);
    if (!mounted) return;
    final raw = text.trim().isEmpty ? '暂无歌词' : text;
    setState(() {
      _lines = _parseLyric(raw);
      _loadingLyric = false;
      _activeLine = 0;
    });
  }

  void _onPositionChanged(Duration pos) {
    if (!mounted) return;
    if (_lines.isEmpty) return;
    final hasTimestamp = _lines.any((e) => e.time != null);
    int idx = 0;
    if (hasTimestamp) {
      for (var i = 0; i < _lines.length; i++) {
        final t = _lines[i].time;
        if (t != null && pos >= t) idx = i;
      }
    } else {
      final dur = _player.duration ?? Duration.zero;
      if (dur.inMilliseconds > 0) {
        final p = (pos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0);
        idx = min(_lines.length - 1, (p * _lines.length).floor());
      }
    }
    if (idx == _activeLine) return;
    setState(() => _activeLine = idx);
    if (_lyricScroll.hasClients) {
      final target = idx * _lineExtent;
      _lyricScroll
          .animateTo(
            target,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOut,
          )
          .catchError((_) {});
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _fmtMs(double ms) => _fmt(Duration(milliseconds: ms.toInt()));

  @override
  void dispose() {
    PlayerService.instance.currentSong.removeListener(_onSongChanged);
    _positionSub?.cancel();
    _playingSub?.cancel();
    _discController.dispose();
    _lyricScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String modeText(DiscoverMode mode) {
      switch (mode) {
        case DiscoverMode.normal:
          return '默认模式';
        case DiscoverMode.familiar:
          return '熟悉模式';
        case DiscoverMode.fresh:
          return '新鲜模式';
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('音乐播放'),
        actions: [
          ValueListenableBuilder<DiscoverMode>(
            valueListenable: PlayerService.instance.discoverMode,
            builder: (context, mode, _) => PopupMenuButton<DiscoverMode>(
              tooltip: '播放模式',
              initialValue: mode,
              onSelected: (value) => PlayerService.instance.setDiscoverMode(value),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: DiscoverMode.normal,
                  child: Text('默认模式（听过+没听过）'),
                ),
                PopupMenuItem(
                  value: DiscoverMode.familiar,
                  child: Text('熟悉模式（只听听过）'),
                ),
                PopupMenuItem(
                  value: DiscoverMode.fresh,
                  child: Text('新鲜模式（只听没听过）'),
                ),
              ],
              child: Container(
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0x1FFFFFFF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.tune, size: 16),
                    const SizedBox(width: 4),
                    Text(modeText(mode), style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: _song == null
            ? const Center(child: Text('请先从听歌页选择一首歌曲'))
            : Column(
                children: [
                  const SizedBox(height: 16),
                  RotationTransition(
                    turns: _discController,
                    child: Container(
                      width: 248,
                      height: 248,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2A2D38), Color(0xFF171922)],
                        ),
                        boxShadow: const [
                          BoxShadow(color: Colors.black38, blurRadius: 18, offset: Offset(0, 10)),
                        ],
                      ),
                      child: ClipOval(
                        child: _song!.coverUrl.isNotEmpty
                            ? Image.network(
                                _song!.coverUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Image.asset('assets/images/car.png', fit: BoxFit.cover),
                              )
                            : Image.asset('assets/images/car.png', fit: BoxFit.cover),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(_song!.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    (_song!.album.trim().isEmpty || _song!.album.trim() == '未知专辑')
                        ? _song!.artist
                        : '${_song!.artist} · ${_song!.album}',
                    style: const TextStyle(color: Color(0xFFB8BDD0)),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: _loadingLyric
                          ? const Center(child: CircularProgressIndicator())
                          : LayoutBuilder(
                              builder: (context, constraints) {
                                final edgePadding = max(0.0, constraints.maxHeight / 2 - _lineExtent / 2);
                                return ListView.builder(
                                  controller: _lyricScroll,
                                  padding: EdgeInsets.symmetric(vertical: edgePadding),
                                  itemExtent: _lineExtent,
                                  itemCount: _lines.length,
                                  itemBuilder: (_, i) {
                                    final active = i == _activeLine;
                                    return Align(
                                      alignment: Alignment.center,
                                      child: Text(
                                        _lines[i].text,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          height: 1.4,
                                          fontSize: active ? 18 : 15,
                                          fontWeight: active ? FontWeight.w700 : FontWeight.w400,
                                          color: active ? Colors.white : const Color(0xFF8C93A8),
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  StreamBuilder<Duration>(
                    stream: _player.positionStream,
                    builder: (context, posSnap) {
                      final pos = posSnap.data ?? Duration.zero;
                      return StreamBuilder<Duration?>(
                        stream: _player.durationStream,
                        builder: (context, durSnap) {
                          final dur = durSnap.data ?? Duration.zero;
                          final maxMs = dur.inMilliseconds <= 0 ? 1.0 : dur.inMilliseconds.toDouble();
                          final value = pos.inMilliseconds.clamp(0, dur.inMilliseconds).toDouble();
                          final visualValue = _draggingProgress
                              ? (_dragMs ?? value).clamp(0, maxMs).toDouble()
                              : value;
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Column(
                              children: [
                                StreamBuilder<Duration>(
                                  stream: _player.bufferedPositionStream,
                                  builder: (context, bufferSnap) {
                                    final buffered = bufferSnap.data ?? Duration.zero;
                                    final bufferedMs = buffered.inMilliseconds
                                        .clamp(0, dur.inMilliseconds)
                                        .toDouble();
                                    final playedFactor =
                                        maxMs <= 0 ? 0.0 : (visualValue / maxMs).clamp(0.0, 1.0);
                                    final bufferedFactor =
                                        maxMs <= 0 ? 0.0 : (bufferedMs / maxMs).clamp(0.0, 1.0);
                                    return SizedBox(
                                      height: 52,
                                      child: LayoutBuilder(
                                        builder: (context, c) {
                                          final bubbleLeft = (playedFactor * c.maxWidth)
                                              .clamp(16.0, c.maxWidth - 16.0)
                                              .toDouble();
                                          return GestureDetector(
                                            behavior: HitTestBehavior.translucent,
                                            onTapDown: (d) {
                                              final x = d.localPosition.dx.clamp(0.0, c.maxWidth).toDouble();
                                              final ms = (x / c.maxWidth) * maxMs;
                                              _player.seek(Duration(milliseconds: ms.toInt()));
                                            },
                                            child: Stack(
                                              children: [
                                                if (_draggingProgress)
                                                  Positioned(
                                                    left: bubbleLeft - 22,
                                                    top: 0,
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius: BorderRadius.circular(10),
                                                      ),
                                                      child: Text(
                                                        _fmtMs(visualValue),
                                                        style: const TextStyle(
                                                          color: Colors.black,
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                Positioned(
                                                  left: 0,
                                                  right: 0,
                                                  bottom: 16,
                                                  child: Container(
                                                    height: 6,
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFF2E3446),
                                                      borderRadius: BorderRadius.circular(999),
                                                    ),
                                                  ),
                                                ),
                                                Positioned(
                                                  left: 0,
                                                  right: 0,
                                                  bottom: 16,
                                                  child: Align(
                                                    alignment: Alignment.centerLeft,
                                                    child: FractionallySizedBox(
                                                      widthFactor: bufferedFactor,
                                                      child: Container(
                                                        height: 6,
                                                        decoration: BoxDecoration(
                                                          color: const Color(0xFF555F79),
                                                          borderRadius: BorderRadius.circular(999),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                Positioned(
                                                  left: 0,
                                                  right: 0,
                                                  bottom: 16,
                                                  child: Align(
                                                    alignment: Alignment.centerLeft,
                                                    child: FractionallySizedBox(
                                                      widthFactor: playedFactor,
                                                      child: Container(
                                                        height: 6,
                                                        decoration: BoxDecoration(
                                                          gradient: const LinearGradient(
                                                            colors: [Color(0xFF8AB4FF), Colors.white],
                                                          ),
                                                          borderRadius: BorderRadius.circular(999),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                                Positioned(
                                                  left: 0,
                                                  right: 0,
                                                  bottom: 8,
                                                  child: SliderTheme(
                                                    data: SliderTheme.of(context).copyWith(
                                                      trackHeight: 20,
                                                      activeTrackColor: Colors.transparent,
                                                      inactiveTrackColor: Colors.transparent,
                                                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                                                      overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                                                      thumbColor: Colors.white,
                                                      overlayColor: const Color(0x338AB4FF),
                                                    ),
                                                    child: Slider(
                                                      min: 0,
                                                      max: maxMs,
                                                      value: visualValue,
                                                      onChangeStart: (v) {
                                                        setState(() {
                                                          _draggingProgress = true;
                                                          _dragMs = v;
                                                        });
                                                      },
                                                      onChanged: (v) {
                                                        setState(() {
                                                          _draggingProgress = true;
                                                          _dragMs = v;
                                                        });
                                                      },
                                                      onChangeEnd: (v) {
                                                        _player.seek(Duration(milliseconds: v.toInt()));
                                                        setState(() {
                                                          _draggingProgress = false;
                                                          _dragMs = null;
                                                        });
                                                      },
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    );
                                  },
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(_fmt(pos), style: const TextStyle(color: Color(0xFFB8BDD0))),
                                    Text(_fmt(dur), style: const TextStyle(color: Color(0xFFB8BDD0))),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                  StreamBuilder<PlayerState>(
                    stream: _player.playerStateStream,
                    builder: (context, snap) {
                      final playing = snap.data?.playing ?? false;
                      return ValueListenableBuilder<PlayMode>(
                        valueListenable: PlayerService.instance.playMode,
                        builder: (context, mode, __) => Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              onPressed: PlayerService.instance.hasPrevious
                                  ? PlayerService.instance.playPrevious
                                  : null,
                              icon: const Icon(Icons.skip_previous, size: 36),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              onPressed: playing ? _player.pause : _player.play,
                              icon: Icon(
                                playing ? Icons.pause_circle_filled : Icons.play_circle_fill,
                                size: 68,
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              onPressed: PlayerService.instance.hasNext
                                  ? PlayerService.instance.playNext
                                  : null,
                              icon: const Icon(Icons.skip_next, size: 36),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              onPressed: PlayerService.instance.togglePlayMode,
                              icon: Icon(
                                Icons.shuffle,
                                size: 28,
                                color: mode == PlayMode.shuffle
                                    ? Colors.white
                                    : const Color(0xFF8C93A8),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ),
      ),
    );
  }
}
