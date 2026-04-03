import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../services/app_session.dart';
import '../services/listen_stats_service.dart';
import 'root_tabs_page.dart';

class SplashVideoPage extends StatefulWidget {
  const SplashVideoPage({super.key});

  @override
  State<SplashVideoPage> createState() => _SplashVideoPageState();
}

class _SplashVideoPageState extends State<SplashVideoPage> {
  late final VideoPlayerController _controller;
  bool _jumped = false;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.asset('assets/videos/start.mp4');
    _init();
  }

  Future<void> _init() async {
    await AppSession.init();
    await ListenStatsService.instance.init();
    try {
      await _controller.initialize();
    } catch (_) {
      if (!mounted) return;
      _goNext();
      return;
    }
    if (!mounted) return;
    _controller.play();
    _controller.addListener(() {
      if (_jumped || !_controller.value.isInitialized) return;
      final value = _controller.value;
      if (value.position >= value.duration && !value.isPlaying) {
        _goNext();
      }
    });
    setState(() {});
  }

  void _goNext() {
    if (_jumped || !mounted) return;
    _jumped = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const RootTabsPage()),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_controller.value.isInitialized) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          FittedBox(
            fit: BoxFit.cover,
            child: SizedBox(
              width: _controller.value.size.width,
              height: _controller.value.size.height,
              child: VideoPlayer(_controller),
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            right: 12,
            child: TextButton(
              onPressed: _goNext,
              style: TextButton.styleFrom(
                backgroundColor: Colors.black45,
                foregroundColor: Colors.white,
              ),
              child: const Text('跳过'),
            ),
          ),
        ],
      ),
    );
  }
}
