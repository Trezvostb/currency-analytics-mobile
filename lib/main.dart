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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B58)),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F8F6),
      ),
      home: ConverterScreen(
        api: api,
        cacheService: cacheService,
      ),
    );
  }
}
