import 'package:flutter/material.dart';
import '../services/backend_api.dart';
import '../services/app_session.dart';
import '../services/player_service.dart';

class ListenVideoPage extends StatefulWidget {
  const ListenVideoPage({super.key});

  @override
  State<ListenVideoPage> createState() => _ListenVideoPageState();
}

class _ListenVideoPageState extends State<ListenVideoPage> {
  final BackendApi _api = BackendApi();
  late Future<List<SongItem>> _futureSongs;
  final Map<int, String> _artistOverrides = {};
  final Set<int> _artistResolving = <int>{};

  @override
  void initState() {
    super.initState();
    _futureSongs = _api.getSongs();
  }

  void _reload() {
    setState(() {
      _artistOverrides.clear();
      _artistResolving.clear();
      _futureSongs = _api.getSongs();
    });
  }

  String _stripLyricTag(String line) {
    return line
        .replaceAll(RegExp(r'^\[[^\]]+\]'), '')
        .replaceAll(RegExp(r'^(歌手|Artist|artist)\s*[:：]\s*'), '')
        .trim();
  }

  String? _artistFromLyric(String lyric, String title) {
    final rows = lyric
        .split('\n')
        .map(_stripLyricTag)
        .where((e) => e.isNotEmpty)
        .toList();
    if (rows.isEmpty) return null;
    final candidates = rows.take(2).where((e) => e != title).toList();
    if (candidates.isEmpty) return null;
    return candidates.first;
  }

  Future<void> _resolveArtists(List<SongItem> songs) async {
    for (final song in songs) {
      if (song.id <= 0) continue;
      final hasArtist = song.artist.trim().isNotEmpty && song.artist.trim() != '未知歌手';
      if (hasArtist || song.lyricUrl.trim().isEmpty) continue;
      if (_artistOverrides.containsKey(song.id) || _artistResolving.contains(song.id)) continue;
      _artistResolving.add(song.id);
      try {
        final lyric = await _api.getLyricText(song.lyricUrl);
        final artist = _artistFromLyric(lyric, song.title);
        if (!mounted) return;
        if (artist != null && artist.isNotEmpty) {
          setState(() {
            _artistOverrides[song.id] = artist;
          });
        }
      } catch (_) {
      } finally {
        _artistResolving.remove(song.id);
      }
    }
  }

  String _displayArtist(SongItem song) {
    if (_artistOverrides.containsKey(song.id)) return _artistOverrides[song.id]!;
    final raw = song.artist.trim();
    if (raw.isEmpty || raw == '未知歌手') return '未知歌手';
    return raw;
  }

  String _displayMeta(SongItem song) {
    final artist = _displayArtist(song);
    final album = song.album.trim();
    final hasAlbum = album.isNotEmpty && album != '未知专辑';
    if (!hasAlbum) return artist;
    return '$artist · $album';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('听歌'),
        actions: [
          IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
        ],
      ),
      body: ValueListenableBuilder<String?>(
        valueListenable: AppSession.tokenNotifier,
        builder: (context, token, _) => FutureBuilder<List<SongItem>>(
          future: _futureSongs,
          builder: (context, snapshot) {
            if (token == null) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('请先登录后再听歌'),
                ),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('加载失败：${snapshot.error}'),
                ),
              );
            }
            final songs = snapshot.data ?? const [];
            if (songs.isEmpty) {
              return const Center(child: Text('暂无歌曲，请先在后台同步资源'));
            }
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _resolveArtists(songs);
            });
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: songs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (_, i) {
                final song = songs[i];
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1B1E27),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: song.coverUrl.isNotEmpty
                            ? Image.network(
                                song.coverUrl,
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Image.asset(
                                  'assets/images/car.png',
                                  width: 56,
                                  height: 56,
                                  fit: BoxFit.cover,
                                ),
                              )
                            : Image.asset(
                                'assets/images/car.png',
                                width: 56,
                                height: 56,
                                fit: BoxFit.cover,
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(song.title, style: const TextStyle(fontSize: 16)),
                            const SizedBox(height: 4),
                            Text(
                              _displayMeta(song),
                              style: const TextStyle(fontSize: 13, color: Color(0xFFB8BDD0)),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () async {
                          await PlayerService.instance.playPlaylist(songs, i);
                          if (!context.mounted) return;
                          Navigator.pushNamed(context, '/now-playing');
                        },
                        icon: const Icon(Icons.play_circle_fill, color: Colors.white70),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
