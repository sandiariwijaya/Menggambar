import 'dart:math' as math;

import 'package:flutter/material.dart';

class StickerDef {
  const StickerDef.asset(this.asset)
      : emoji = null,
        label = null,
        bg = null;
  const StickerDef.emoji(this.emoji)
      : asset = null,
        label = null,
        bg = null;
  const StickerDef.label(this.label, this.bg)
      : asset = null,
        emoji = null;
  final String? asset;
  final String? emoji;
  final String? label;
  final Color? bg;
}

const characterNames = [
  'mochi_bunny',
  'boba_bear',
  'kimchi_cat',
  'idol_star',
  'tteok_buddy',
  'dino_hwaiting',
  'cloud_kkumi',
  'chick_ppiyak',
  'hanbok_mochi',
  'heart_lightstick',
  'panda_saranghae',
  'kimbap_kid',
];

String stickerAsset(String n) => 'assets/stickers/$n.png';

List<StickerDef> _emojis(String s) =>
    [for (final e in s.split(' ')) if (e.trim().isNotEmpty) StickerDef.emoji(e.trim())];

final Map<String, List<StickerDef>> stickerCategories = {
  'Karakter K-Cute': [for (final n in characterNames) StickerDef.asset(stickerAsset(n))],
  'K-Style': [
    const StickerDef.label('사랑해 ♥', Color(0xFFFF4F8B)),
    const StickerDef.label('화이팅!', Color(0xFFFF8A00)),
    const StickerDef.label('대박!', Color(0xFF7A5CFF)),
    const StickerDef.label('안녕~', Color(0xFF00B3A4)),
    const StickerDef.label('귀여워', Color(0xFFFF6FB5)),
    const StickerDef.label('최고 👍', Color(0xFF2D8CFF)),
    const StickerDef.label('Saranghae ♥', Color(0xFFE8457A)),
    const StickerDef.label('Hwaiting!', Color(0xFFFF6A3D)),
    const StickerDef.label('Daebak!', Color(0xFF8E44FF)),
    const StickerDef.label('Annyeong~', Color(0xFF14A38B)),
    const StickerDef.label('Gomawo ♡', Color(0xFFFF5FA2)),
    const StickerDef.label('K-Pop Star ★', Color(0xFFB16CFF)),
    ..._emojis('🫰 🇰🇷 🎤 🎧 💜 🌸 🍜 🍢 🍙 🥢 🧋 🍡 🫶 💫 ✨ 📸'),
  ],
  'Trending': _emojis('😎 🔥 💯 ✨ 🫶 🥳 🤩 😂 🥺 😜 🤪 🤖 👾 👻 🎮 🕹️ 🎧 📱 💎 🚀 🌟 👑 🦄 🌈'),
  'Hewan': _emojis('🐱 🐶 🐰 🐼 🐻 🐨 🐯 🦁 🐸 🐧 🦊 🐹 🦖 🐉 🐙 🦋 🐝 🐞 🐢 🐬 🐳 🦜 🦩 🐥'),
  'Makanan': _emojis('🍕 🍔 🍟 🌭 🍩 🍦 🧋 🍓 🍉 🍫 🍿 🍣 🥟 🧁 🍭 🍰 🍪 🥤 🍌 🍒 🥑 🍇 🍊 🥐'),
  'Alam': _emojis('🌈 ⭐ 🌟 ☀️ 🌙 ☁️ ⚡ ❄️ 🌸 🌻 🌷 🌴 🌊 🪐 ☄️ 🍀 🍁 🌵 🌋 🏝️ 🌍 🔥 💧 🌼'),
  'Hobi': _emojis('⚽ 🏀 🏸 🎨 🖍️ 🎤 🎸 🎹 🥁 🚲 🛹 🎯 🏆 🎪 🎠 🚀 ✈️ 🚗 🏎️ 📚 🧩 🪁 🎬 📷'),
  'Hati & Pesta': _emojis('❤️ 🧡 💛 💚 💙 💜 🩷 🤍 💖 💕 💌 🎀 🎉 🎈 🎁 👑 🎂 🎊 💝 💗 🪅 🥇 🌹 💐'),
};

/// Lembar pilihan stiker dengan ikon yang bergoyang-goyang (animasi).
class StickerSheet extends StatefulWidget {
  const StickerSheet({super.key});

  @override
  State<StickerSheet> createState() => _StickerSheetState();
}

class _StickerSheetState extends State<StickerSheet> with SingleTickerProviderStateMixin {
  late final AnimationController _ctl =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cats = stickerCategories.entries.toList();
    final h = MediaQuery.of(context).size.height;
    return SizedBox(
      height: math.min(h * 0.72, 620),
      child: DefaultTabController(
        length: cats.length,
        child: Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(3)),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Row(
                children: [
                  Icon(Icons.emoji_emotions, color: Color(0xFFFF4F9A)),
                  SizedBox(width: 8),
                  Text('Pilih Stiker', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelStyle: const TextStyle(fontWeight: FontWeight.w800),
              tabs: [for (final c in cats) Tab(text: c.key)],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final c in cats)
                    GridView.builder(
                      padding: const EdgeInsets.all(12),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 92,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                      ),
                      itemCount: c.value.length,
                      itemBuilder: (ctx, i) => _tile(c.value[i], i),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(StickerDef d, int i) {
    Widget content;
    if (d.asset != null) {
      content = Padding(padding: const EdgeInsets.all(4), child: Image.asset(d.asset!));
    } else if (d.label != null) {
      content = Center(
        child: FittedBox(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: d.bg,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: Text(d.label!,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18)),
          ),
        ),
      );
    } else {
      content = Center(child: Text(d.emoji ?? '', style: const TextStyle(fontSize: 40)));
    }
    return AnimatedBuilder(
      animation: _ctl,
      builder: (ctx, child) {
        final t = (_ctl.value + i * 0.137) % 1.0;
        final w = math.sin(t * 2 * math.pi);
        return Transform.translate(
          offset: Offset(0, -5 * w.abs()),
          child: Transform.rotate(
            angle: 0.09 * w,
            child: Transform.scale(scale: 1 + 0.05 * w, child: child),
          ),
        );
      },
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        elevation: 1,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context).pop(d),
          child: content,
        ),
      ),
    );
  }
}
