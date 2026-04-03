import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'pages/listen_video_page.dart';
import 'pages/me_page.dart';
import 'pages/player_page.dart';
import 'pages/splash_video_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.cola.music.audio',
    androidNotificationChannelName: '可乐音乐播放',
    androidNotificationOngoing: true,
  );
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '可乐音乐',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF101115),
        colorScheme: const ColorScheme.dark(
          primary: Colors.white,
          secondary: Color(0xFF151823),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF101115),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        cardColor: const Color(0xFF1B1E27),
      ),
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [
        Locale('zh', 'CN'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const SplashVideoPage(),
      routes: {
        '/listen': (_) => const ListenVideoPage(),
        '/now-playing': (_) => const PlayerPage(),
        '/me': (_) => const MePage(),
      },
    );
  }
}
