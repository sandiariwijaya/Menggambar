import 'package:flutter/material.dart';

import 'welcome_page.dart';

const kPink = Color(0xFFFF4F9A);
const kPurple = Color(0xFF7A5CFF);
const kBlue = Color(0xFF2D9CFF);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CeceApp());
}

class CeceApp extends StatelessWidget {
  const CeceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cece Drawing',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: kPink),
        scaffoldBackgroundColor: const Color(0xFFF3F5FF),
      ),
      home: const WelcomePage(),
    );
  }
}
