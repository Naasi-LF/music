import 'package:flutter/material.dart';

import '../screens/library_page.dart';
import '../theme/aurora_theme.dart';

class AuroraMusicApp extends StatelessWidget {
  const AuroraMusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aurora Music',
      debugShowCheckedModeBanner: false,
      theme: AuroraTheme.dark(),
      home: const LibraryPage(),
    );
  }
}
