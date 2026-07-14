import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'app/aurora_music_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await JustAudioBackground.init(
      androidNotificationChannelId: 'com.example.music.channel.audio',
      androidNotificationChannelName: '正在播放',
      androidNotificationOngoing: true,
      androidShowNotificationBadge: true,
    );
  } catch (_) {
    // 后台服务初始化失败也要保证界面能正常显示。
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFF0F0E0C),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const AuroraMusicApp());
}
