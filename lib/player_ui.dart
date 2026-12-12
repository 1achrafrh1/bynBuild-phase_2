import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'models.dart';

String? parseJoinUrl(String? raw) {
  if (raw == null) return null;
  final u = Uri.tryParse(raw.trim());
  if (u == null || u.scheme != 'http' || u.host.isEmpty) return null;
  if (u.queryParameters['s'] == null || u.queryParameters['t'] == null) return null;
  return u.toString();
}

class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  String? _url;
  bool _handled = false;
  final MobileScannerController _sc = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
  );

  @override
  void initState() {
    super.initState();
    _wake(true);
  }

  Future<void> _wake(bool on) async {
    try {
      if (on) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _wake(false);
    _sc.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture cap) {
    if (_handled) return;
    for (final b in cap.barcodes) {
      final u = parseJoinUrl(b.rawValue);
      if (u != null) {
        _handled = true;
        _sc.stop();
        setState(() => _url = u);
        return;
      }
    }
  }

  void _rescan() {
    setState(() {
      _url = null;
      _handled = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final url = _url;
    if (url != null) return _WebPlayer(url: url, onRescan: _rescan);
    return Scaffold(
      backgroundColor: navy0,
      appBar: AppBar(backgroundColor: navy1, title: const Text('🎮 لاعب')),
      body: Stack(children: [
        MobileScanner(
          controller: _sc,
          onDetect: _onDetect,
          errorBuilder: (context, error, child) => const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('تعذر فتح الكاميرا.\nتأكد من منح إذن الكاميرا للتطبيق.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 17)),
            ),
          ),
        ),
        Center(
          child: Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(border: Border.all(color: gold, width: 4), borderRadius: BorderRadius.circular(24)),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 40,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 24),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(16)),
            child: const Text('وجّه الكاميرا نحو الـ QR الخاص بك في هاتف المسير',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 16)),
          ),
        ),
      ]),
    );
  }
}

class _WebPlayer extends StatefulWidget {
  const _WebPlayer({required this.url, required this.onRescan});
  final String url;
  final VoidCallback onRescan;
  @override
  State<_WebPlayer> createState() => _WebPlayerState();
}

class _WebPlayerState extends State<_WebPlayer> {
  late final WebViewController _c;
  bool _loading = true, _err = false;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(navy0)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) {
            setState(() {
              _loading = true;
              _err = false;
            });
          }
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
        onWebResourceError: (e) {
          if ((e.isForMainFrame ?? true) && mounted) {
            setState(() {
              _err = true;
              _loading = false;
            });
          }
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('الخروج من الغرفة؟'),
            content: const Text('يمكنك الرجوع بنفس الـ QR إذا لم يُغلق المسير الرمز.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لا')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('خروج')),
            ],
          ),
        );
        if (ok == true && mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: navy0,
        body: SafeArea(
          child: Stack(children: [
            if (!_err) WebViewWidget(controller: _c),
            if (_loading && !_err) const Center(child: CircularProgressIndicator(color: gold)),
            if (_err)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('📡', style: TextStyle(fontSize: 60)),
                    const SizedBox(height: 12),
                    const Text('تعذر الاتصال بالمسير.\nتأكد أن هاتفك متصل بنقطة اتصال المسير.',
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 17, height: 1.6)),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _err = false;
                          _loading = true;
                        });
                        _c.loadRequest(Uri.parse(widget.url));
                      },
                      child: const Text('إعادة المحاولة'),
                    ),
                    TextButton(onPressed: widget.onRescan, child: const Text('مسح من جديد')),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
