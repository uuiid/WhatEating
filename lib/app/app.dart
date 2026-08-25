import 'package:flutter/material.dart';

import '../presentation/pages/home_page.dart';

/// 应用根组件：负责主题与路由配置。
class WhatEatingApp extends StatelessWidget {
  const WhatEatingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '今天吃什么',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFE8590C)),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}
