import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Minimal WebView surface used to render legal pages (Privacy Policy /
/// Support) from the arena's UI. Not part of the gray flow itself.
class LegalPageStage extends StatefulWidget {
  const LegalPageStage({super.key, required this.title, required this.url});

  final String title;
  final String url;

  @override
  State<LegalPageStage> createState() => _LegalPageStageState();
}

class _LegalPageStageState extends State<LegalPageStage> {
  late final WebViewController _ctl;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _ctl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() => _loading = true);
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _loading = false);
        },
      ))
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1B0033),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1B0033),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(
          widget.title,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _ctl),
          if (_loading)
            const Center(
              child: CircularProgressIndicator(color: Color(0xFFFFB300)),
            ),
        ],
      ),
    );
  }
}
