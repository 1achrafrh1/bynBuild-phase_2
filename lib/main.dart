import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'host_ui.dart';
import 'models.dart';
import 'player_ui.dart';
import 'widgets.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: navy0,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Party Games',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: gold,
        scaffoldBackgroundColor: navy0,
      ),
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child ?? const SizedBox()),
      home: const Home(),
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _go(Widget page) {
    HapticFeedback.mediumImpact();
    Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
    ));
  }

  Widget _big(String emoji, String title, String sub, List<Color> colors, Color fg, VoidCallback f) {
    return GestureDetector(
      onTap: f,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 22),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors),
          borderRadius: BorderRadius.circular(26),
          boxShadow: [BoxShadow(color: colors.first.withAlpha(90), blurRadius: 22, offset: const Offset(0, 8))],
        ),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 44)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: fg)),
              const SizedBox(height: 4),
              Text(sub, style: TextStyle(fontSize: 13.5, color: fg.withAlpha(190), height: 1.4)),
            ]),
          ),
          Icon(Icons.chevron_left_rounded, size: 32, color: fg),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(center: Alignment(0, -1.1), radius: 1.3, colors: [navy2, navy0]),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(children: [
              const Spacer(),
              AnimatedBuilder(
                animation: _c,
                builder: (_, child) => Transform.translate(offset: Offset(0, -8 * _c.value), child: child),
                child: const Text('🎮', style: TextStyle(fontSize: 84)),
              ),
              const Text('Party Games',
                  style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, color: gold, shadows: [Shadow(color: goldDark, blurRadius: 24)])),
              const SizedBox(height: 4),
              const Text('اجمع أصدقاءك، أنشئ غرفتك، وابدأ التحدي!', style: TextStyle(color: Colors.white60)),
              const Spacer(),
              _big('🎙', 'المسير', 'أنشئ الغرفة وشارك رموز الانضمام', const [gold, goldDark], const Color(0xFF2A1A00), () => _go(const HostPage())),
              const SizedBox(height: 14),
              _big('🎮', 'لاعب', 'امسح الـ QR الخاص بك وادخل الغرفة', const [navy2, Color(0xFF2C3E7A)], Colors.white, () => _go(const PlayerPage())),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
                  Text('🎭 المافيا', style: TextStyle(color: Colors.white54, fontSize: 13)),
                  Text('   •   ', style: TextStyle(color: Colors.white24)),
                  Text('🎨 ارسم وخمّن', style: TextStyle(color: Colors.white38, fontSize: 13)),
                  Text('   •   ', style: TextStyle(color: Colors.white24)),
                  UnoLogo(size: 15, color: Colors.white38),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
