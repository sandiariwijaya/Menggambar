import 'package:flutter/material.dart';

/// Pita kecil kredit pembuat aplikasi di bawah setiap halaman.
class CreditRibbon extends StatelessWidget {
  const CreditRibbon({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [Color(0xFF3B2A7A), Color(0xFF7A5CFF), Color(0xFF3B2A7A)]),
      ),
      child: const Text(
        'Warung Aplikasi Madiun - 081330209797',
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.3),
      ),
    );
  }
}
