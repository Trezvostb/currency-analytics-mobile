// Flutter 3.50 marks this SDK library deprecated before its suggested package
// is available as a dependency in standard Flutter projects.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'screens/converter_screen.dart';
import 'services/cache_service.dart';
import 'services/frankfurter_api.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    this.api,
    this.cacheService,
  });

  final FrankfurterApi? api;
  final CacheService? cacheService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Currency Analytics',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF176B58),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE3EAE7)),
          ),
        ),
        scaffoldBackgroundColor: const Color(0xFFF5F8F6),
      ),
      home: ConverterScreen(
        api: api,
        cacheService: cacheService,
      ),
    );
  }
}
