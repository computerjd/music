import 'dart:convert';
import 'package:http/http.dart' as http;

class SongItem {
  final int id;
  final String title;
  final String artist;
  final String album;
  final String coverUrl;
  final String audioUrl;
  final String lyricUrl;
  final int durationSec;
  final int status;

  SongItem({
    required this.id,
    required this.title,
    required this.artist,
    required this.album,
    required this.coverUrl,
    required this.audioUrl,
    required this.lyricUrl,
    required this.durationSec,
    required this.status,
  });

  factory SongItem.fromJson(Map<String, dynamic> json) {
    return SongItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title']?.toString() ?? '',
      artist: json['artist']?.toString() ?? '',
      album: json['album']?.toString() ?? '',
      coverUrl: json['coverUrl']?.toString() ?? '',
      audioUrl: json['audioUrl']?.toString() ?? '',
      lyricUrl: json['lyricUrl']?.toString() ?? '',
      durationSec: (json['durationSec'] as num?)?.toInt() ?? 0,
      status: (json['status'] as num?)?.toInt() ?? 1,
    );
  }
}

class BackendApi {
  static const _primaryBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://music.nhqzhw.cn',
  );
  static const _fallbackBaseUrl = 'http://38.76.193.235';

  List<String> get _baseUrls {
    if (_primaryBaseUrl == _fallbackBaseUrl) {
      return [_primaryBaseUrl];
    }
    return [_primaryBaseUrl, _fallbackBaseUrl];
  }

  Uri _uri(String baseUrl, String path) => Uri.parse('$baseUrl$path');

  Future<Map<String, dynamic>> _getJson(String path, {Map<String, dynamic>? body}) async {
    Exception? lastError;
    for (final base in _baseUrls) {
      try {
        final resp = body == null
            ? await http.get(_uri(base, path)).timeout(const Duration(seconds: 12))
            : await http
                .post(
                  _uri(base, path),
                  headers: {'Content-Type': 'application/json'},
                  body: jsonEncode(body),
                )
                .timeout(const Duration(seconds: 12));
        if (resp.statusCode != 200) {
          throw Exception('请求失败(${resp.statusCode}) @ $base');
        }
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        if (data['code'] != 0) {
          throw Exception(data['message']?.toString() ?? '业务失败 @ $base');
        }
        return data;
      } catch (e) {
        lastError = Exception(e.toString());
      }
    }
    throw lastError ?? Exception('请求失败');
  }

  Future<List<SongItem>> getSongs() async {
    final body = await _getJson('/api/v1/songs');
    final list = (body['data'] as List<dynamic>? ?? [])
        .map((e) => SongItem.fromJson(e as Map<String, dynamic>))
        .toList();
    return list;
  }

  Future<String> login(String username, String password) async {
    final body = await _getJson(
      '/api/v1/auth/login',
      body: {'username': username, 'password': password},
    );
    final data = body['data'] as Map<String, dynamic>? ?? {};
    return data['token']?.toString() ?? '';
  }

  Future<void> register(String username, String password, String nickname) async {
    await _getJson(
      '/api/v1/auth/register',
      body: {
        'username': username,
        'password': password,
        'nickname': nickname,
      },
    );
  }

  Future<String> getLyricText(String lyricUrl) async {
    if (lyricUrl.isEmpty) return '';
    final resp = await http.get(Uri.parse(lyricUrl)).timeout(const Duration(seconds: 12));
    if (resp.statusCode != 200) return '';
    return utf8.decode(resp.bodyBytes);
  }
}
