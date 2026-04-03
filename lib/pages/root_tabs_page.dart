import 'package:flutter/material.dart';
import 'listen_video_page.dart';
import 'me_page.dart';
import 'player_page.dart';

class RootTabsPage extends StatefulWidget {
  const RootTabsPage({super.key});

  @override
  State<RootTabsPage> createState() => _RootTabsPageState();
}

class _RootTabsPageState extends State<RootTabsPage> {
  int _index = 2;
  final List<Widget> _pages = const [
    ListenVideoPage(),
    PlayerPage(),
    MePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _index,
        backgroundColor: const Color(0xFF151823),
        selectedItemColor: Colors.white,
        unselectedItemColor: const Color(0xFF8A8FA4),
        type: BottomNavigationBarType.fixed,
        onTap: (value) => setState(() => _index = value),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.music_note), label: '听歌'),
          BottomNavigationBarItem(icon: Icon(Icons.play_circle_fill), label: '播放'),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: '我的'),
        ],
      ),
    );
  }
}
