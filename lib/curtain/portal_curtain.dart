import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../wire/beacon.dart';
import '../wire/crown_store.dart';
import '../wire/masked_http.dart';
import '../wire/push_courier.dart';
import '../wire/signal_poll.dart';
import 'no_signal_curtain.dart';

// ============================================================
// PORTAL CURTAIN — full-screen WebView (gray content)
// ============================================================
// Hosts the content link with: forged device UA, both orientations,
// stable system UI, external-scheme hand-off, redirect-loop retry,
// live connectivity guard, warm push link loading, file uploads
// via native MethodChannel, third-party cookies, media autoplay and
// safe-area / keyboard JS fixes.
//
// See lib/curtain/README-equivalent inside .cursor/rules for every
// invariant this class enforces.
// ============================================================

class PortalCurtain extends StatefulWidget {
  const PortalCurtain({
    super.key,
    required this.portalLink,
    required this.store,
    required this.pushCourier,
    required this.signalPoll,
  });

  final String portalLink;
  final CrownStore store;
  final PushCourier pushCourier;
  final SignalPoll signalPoll;

  @override
  State<PortalCurtain> createState() => _PortalCurtainState();
}

class _PortalCurtainState extends State<PortalCurtain>
    with WidgetsBindingObserver {
  late final WebViewController _web;
  bool _spinner = true;
  bool _offlineShown = false;
  String? _lastMainFrame;
  int _redirectRetries = 0;

  // Beacon funnel state:
  //   _portalReached — flips true on the FIRST error-free onPageFinished
  //     so `portal_offer_reached` is emitted exactly once per session.
  //   _pageHadError — reset on every navigation; blocks a false "reached"
  //     if a mid-navigation error fires before onPageFinished.
  bool _portalReached = false;
  bool _pageHadError = false;

  StreamSubscription<List<ConnectivityResult>>? _pulseSub;
  Timer? _offlineDebounce;

  /// [FINGERPRINT] MethodChannel name — kept in sync with
  /// android/app/src/main/kotlin/…/MainActivity.kt → `channelName`.
  static const MethodChannel _uploadChannel =
      MethodChannel('prankster/upload');

  // URL classifiers, mirrored by the JS probe.
  static final RegExp _depositRx = RegExp(
      r'(deposit|cashier|top.?up|replenish|payment|checkout|wallet|пополн|депозит|касс|оплат|внести|платеж)',
      caseSensitive: false);
  static final RegExp _registerRx = RegExp(
      r'(sign.?up|regist|create.?account|onboarding|регистрац|зарегистр)',
      caseSensitive: false);
  static final RegExp _loginRx = RegExp(
      r'(sign.?in|log.?in|log.?on|/auth\b|authoriz|войти|вход|авториз)',
      caseSensitive: false);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _lockChrome();
    Beacon.enter('portal');
    Beacon.fire('portal_open');
    _buildController();

    widget.pushCourier.onLive = (String link) {
      if (mounted) _web.loadRequest(Uri.parse(link));
    };

    _pulseSub = widget.signalPoll.pulse.listen(
      (List<ConnectivityResult> r) {
        final bool allNone = r.isNotEmpty &&
            r.every((ConnectivityResult e) => e == ConnectivityResult.none);
        if (!allNone) {
          _offlineDebounce?.cancel();
          return;
        }
        // Debounce so a brief VPN handoff does not flash the offline screen.
        _offlineDebounce?.cancel();
        _offlineDebounce = Timer(const Duration(milliseconds: 700), () {
          _openOffline();
        });
      },
    );
  }

  void _lockChrome() {
    // Keep the navigation bar always drawn (transparent) so its
    // geometry never changes when the IME opens. immersiveSticky would
    // force Android to re-show the nav bar when a text field is focused;
    // on 3-button navigation that triggers a WebView layout jump — the
    // classic "keyboard makes the page dance" bug on Android in landscape.
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: <SystemUiOverlay>[SystemUiOverlay.bottom],
    );
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
      systemNavigationBarContrastEnforced: false,
    ));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _lockChrome();
      Beacon.fire('portal_foreground');
    } else if (state == AppLifecycleState.paused) {
      Beacon.fire('portal_background');
    }
  }

  void _buildController() {
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(foolHttp.userAgent)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..addJavaScriptChannel(
        'PranksterBeacon',
        onMessageReceived: (JavaScriptMessage m) => _onWebSignal(m.message),
      )
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          _pageHadError = false;
          if (mounted) setState(() => _spinner = true);
        },
        onPageFinished: (String url) {
          if (mounted) setState(() => _spinner = false);
          _redirectRetries = 0;
          _killSafeArea();
          _wireKeyboardScroll();
          _installBeaconProbe();
          _trackPage(url);
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;
          _pageHadError = true;
          final String d = err.description.toLowerCase();
          final bool loop = d.contains('too_many_redirects') ||
              d.contains('too many redirects') ||
              err.errorCode == -1007 ||
              err.errorCode == -9;

          final String reason = _classifyError(err);
          final String failed = _lastMainFrame ?? widget.portalLink;
          final String host = Uri.tryParse(failed)?.host ?? '';
          Beacon.fire('portal_error');
          Beacon.tag('portal_error_reason', reason);
          Beacon.tag('portal_last_error',
              '${err.errorCode}:${err.description}');
          if (host.isNotEmpty) Beacon.tag('portal_error_host', host);
          if (!_portalReached) {
            Beacon.fire('portal_offer_unreachable');
            Beacon.tag('offer_reached', 'false');
            Beacon.tag('offer_unreachable_reason', reason);
          } else {
            Beacon.fire('portal_error_after_load');
          }

          // Redirect-loop recovery — up to 3 automatic retries at the
          // last known main-frame URL. Anything else drops offline.
          if (loop && _lastMainFrame != null && _redirectRetries < 3) {
            _redirectRetries++;
            _web.loadRequest(Uri.parse(_lastMainFrame!));
            return;
          }

          // Cover the native error page immediately, then decide.
          if (mounted) setState(() => _spinner = true);
          final bool dnsOrDrop = d.contains('name_not_resolved') ||
              d.contains('err_name_not_resolved') ||
              d.contains('internet_disconnected') ||
              d.contains('network_changed') ||
              err.errorCode == -105 ||
              err.errorCode == -106 ||
              err.errorCode == -21;
          if (dnsOrDrop) {
            _openOffline();
          } else {
            _maybeOffline();
          }
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> inApp = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (inApp.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMainFrame = req.url;
            return NavigationDecision.navigate;
          }
          Beacon.fire('portal_external');
          Beacon.tag('portal_external_scheme', uri.scheme);
          _openOutside(uri);
          return NavigationDecision.prevent;
        },
      ));

    _tuneAndroid();
    _web.loadRequest(Uri.parse(widget.portalLink));
  }

  void _tuneAndroid() {
    if (!Platform.isAndroid) return;
    if (_web.platform is! AndroidWebViewController) return;
    final AndroidWebViewController a =
        _web.platform as AndroidWebViewController;

    // Inline autoplay video (no full-screen takeover, no tap-to-start).
    a.setMediaPlaybackRequiresUserGesture(false);

    // Auto-grant Protected Media ID (DRM) and other opt-in permissions
    // so partner video streams and OAuth pop-ups do not stall on a
    // permission modal we can never dismiss from the shell side.
    a.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest req) => req.grant(),
    );

    // Wire the site's <input type="file"> to the native chooser via the
    // MethodChannel bound in MainActivity — no file_picker dependency
    // (see gray_part_pitfalls.md §1).
    a.setOnShowFileSelector(_pickFiles);

    // Third-party cookies are required for OAuth / payment provider
    // sessions to survive the redirect back to the partner domain.
    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(a, true);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final List<Object?>? picked = await _uploadChannel
          .invokeMethod<List<Object?>>('pick', <String, Object>{
        'multiple': params.mode == FileSelectorMode.openMultiple,
        'mimeTypes': params.acceptTypes
            .where((String t) => t.trim().isNotEmpty)
            .toList(),
      });
      if (picked == null) return const <String>[];
      return picked.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _openOutside(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  /// Probe-then-show: used for WebView load errors, which may be transient.
  Future<void> _maybeOffline() async {
    if (_offlineShown) return;
    final bool online = await widget.signalPoll.checkOnline();
    if (online) return;
    _openOffline();
  }

  /// Immediately swap to the offline curtain. Retry rebuilds the WebView
  /// at the last known main-frame URL so the session context survives.
  void _openOffline() {
    if (_offlineShown || !mounted) return;
    _offlineShown = true;
    final String current = _lastMainFrame ?? widget.portalLink;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => NoSignalCurtain(
          onRetryBuild: (_) => PortalCurtain(
            portalLink: current,
            store: widget.store,
            pushCourier: widget.pushCourier,
            signalPoll: widget.signalPoll,
          ),
        ),
      ),
    );
  }

  // Scrolls the focused input above the keyboard. Uses behavior:'auto'
  // and a SINGLE delayed pass to avoid fighting the keyboard animation.
  void _wireKeyboardScroll() {
    _web.runJavaScript(r'''
(function(){
  if (window.__pkKbFix) return; window.__pkKbFix = true;
  function isField(el){return el&&(el.tagName==='INPUT'||el.tagName==='TEXTAREA'||el.isContentEditable);}
  function bring(){
    var el=document.activeElement; if(!isField(el))return;
    var vp=window.visualViewport;
    if(vp){
      var r=el.getBoundingClientRect(); var bottom=vp.offsetTop+vp.height;
      if(r.bottom>bottom-20||r.top<vp.offsetTop){el.scrollIntoView({behavior:'auto',block:'nearest'});}
    } else { el.scrollIntoView({behavior:'auto',block:'nearest'}); }
  }
  document.addEventListener('focusin',function(e){ if(isField(e.target)) setTimeout(bring,350); });
  if(window.visualViewport){
    var prev=window.visualViewport.height;
    window.visualViewport.addEventListener('resize',function(){
      var h=window.visualViewport.height; if(h<prev) setTimeout(bring,120); prev=h;
    });
  }
})();
''');
  }

  // Zeroes out site-defined safe-area CSS variables so notched devices
  // do not render a white band under the cutout. Never touches
  // padding-left/right on html/body/#app/#root (see
  // webview_safe_area_injection.mdc) so partner layouts keep their gutters.
  void _killSafeArea() {
    _web.runJavaScript(r'''
(function(){
  if(window.__pkSa) return; window.__pkSa=true;
  var ID='__pk_sa';
  var CSS=':root{--safe-area-inset-top:0px!important;--safe-area-inset-right:0px!important;'
    +'--safe-area-inset-bottom:0px!important;--safe-area-inset-left:0px!important;'
    +'--sat:0px!important;--sar:0px!important;--sab:0px!important;--sal:0px!important;'
    +'--safe-top:0px!important;--safe-bottom:0px!important;'
    +'--safe-left:0px!important;--safe-right:0px!important;}'
    +'.gameview-mobile-header,.app-header,.js-safe-top{padding-top:0!important;margin-top:0!important;}';
  function kbOpen(){ if(!window.visualViewport)return false; return window.visualViewport.height<window.innerHeight*0.75; }
  function apply(){
    if(kbOpen())return;
    var head=document.head||document.documentElement; if(!head)return;
    var m=document.querySelector('meta[name="viewport"]');
    if(m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content')||'')){
      var c=(m.getAttribute('content')||'').replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      m.setAttribute('content', c+(c?', ':'')+'viewport-fit=contain');
    }
    var s=document.getElementById(ID);
    if(!s){ s=document.createElement('style'); s.id=ID; head.appendChild(s); }
    if(s.textContent!==CSS) s.textContent=CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var o=history[fn]; history[fn]=function(){var r=o.apply(this,arguments); setTimeout(apply,80); setTimeout(apply,400); return r;};
  });
  window.addEventListener('popstate',function(){setTimeout(apply,80);});
  setInterval(apply,2500);
})();
''');
  }

  // ── Beacon funnel: native page tracking ─────────────────────────

  void _trackPage(String url) {
    final Uri? uri = Uri.tryParse(url);
    final String label = uri == null ? url : '${uri.host}${uri.path}';
    Beacon.label('portal:$label');
    Beacon.fire('portal_page');
    Beacon.tag('portal_last_url', url);
    if (!_portalReached && !_pageHadError) {
      _portalReached = true;
      Beacon.fire('portal_offer_reached');
      Beacon.tag('offer_reached', 'true');
      if (uri?.host != null) Beacon.tag('offer_host', uri!.host);
    }
    if (_depositRx.hasMatch(url)) {
      Beacon.fire('portal_cashier_page');
      Beacon.tag('reached_cashier', 'true');
    }
    _trackAuthPage(url);
  }

  void _trackAuthPage(String url) {
    if (_registerRx.hasMatch(url)) {
      Beacon.fire('portal_register_page');
      Beacon.tag('reached_register', 'true');
    } else if (_loginRx.hasMatch(url)) {
      Beacon.fire('portal_login_page');
      Beacon.tag('reached_login', 'true');
    }
  }

  static String _classifyError(WebResourceError err) {
    final String d = err.description.toLowerCase();
    final int c = err.errorCode;
    if (d.contains('connection_refused') ||
        d.contains('connection refused')) {
      return 'connection_refused';
    }
    if (d.contains('too_many_redirects') ||
        d.contains('too many redirects')) {
      return 'redirect_loop';
    }
    if (d.contains('name_not_resolved') ||
        d.contains('address_unreachable') ||
        d.contains('unknownhost') ||
        c == -2) {
      return 'dns_unresolved';
    }
    if (d.contains('timed out') || d.contains('timeout') || c == -8) {
      return 'timeout';
    }
    if (d.contains('internet_disconnected') ||
        d.contains('network_changed') ||
        c == -6) {
      return 'no_network';
    }
    if (d.contains('connection_reset')) return 'connection_reset';
    if (d.contains('connection_closed') || d.contains('empty_response')) {
      return 'connection_closed';
    }
    if (d.contains('ssl') || d.contains('cert') || c == -11) {
      return 'ssl_error';
    }
    if (d.contains('blocked')) return 'blocked';
    return 'other';
  }

  // ── Beacon funnel: in-page JS probe ────────────────────────────

  void _installBeaconProbe() {
    _web.runJavaScript(r'''
(function(){
  if (window.__pranksterBeacon) return; window.__pranksterBeacon = true;
  function send(t){ try { PranksterBeacon.postMessage(t); } catch(e){} }
  var DEP=/(deposit|cashier|top.?up|add funds|replenish|payment|pay now|checkout|withdraw|пополн|депозит|касс|оплат|внести|вывод|платеж)/i;
  var REG=/(sign.?up|regist|create.?account|регистрац|зарегистр)/i;
  var LOG=/(sign.?in|log.?in|log.?on|войти|вход|авториз)/i;
  var lastPath='';
  function reportPath(){ var p=location.pathname+location.search; if(p!==lastPath){ lastPath=p; send('path:'+p);} }
  reportPath();
  ['pushState','replaceState'].forEach(function(fn){ var o=history[fn]; history[fn]=function(){ var r=o.apply(this,arguments); setTimeout(reportPath,60); return r; }; });
  window.addEventListener('popstate',function(){ setTimeout(reportPath,60); });
  document.addEventListener('click',function(e){
    try{ var el=e.target;
      for(var i=0;i<4&&el;i++){
        var t=((el.innerText||el.value||(el.getAttribute&&el.getAttribute('aria-label'))||'')+'').trim();
        if(t){ if(DEP.test(t)){send('deposit_click:'+t.slice(0,60));return;}
               if(REG.test(t)){send('register_click:'+t.slice(0,60));return;}
               if(LOG.test(t)){send('login_click:'+t.slice(0,60));return;} }
        el=el.parentElement;
      }
    }catch(x){}
  },true);
  document.addEventListener('submit',function(e){
    try{ var f=e.target;
      var pw=f.querySelectorAll?f.querySelectorAll('input[type="password"]'):[];
      var blob=((f.innerText||'')+' '+(f.getAttribute('action')||'')+' '+(f.className||''));
      var confirm=f.querySelector&&(f.querySelector('input[name*="confirm" i]')||f.querySelector('input[name*="repeat" i]'));
      if(pw&&pw.length>=2){send('auth_submit:register');return;}
      if(pw&&pw.length===1){ send('auth_submit:'+((confirm||REG.test(blob))?'register':'login')); return; }
      if(REG.test(blob)){send('auth_submit:register');return;}
      if(LOG.test(blob)){send('auth_submit:login');return;}
      send('form_submit');
    }catch(x){ send('form_submit'); }
  },true);
})();
''');
  }

  void _onWebSignal(String raw) {
    final int i = raw.indexOf(':');
    final String type = i < 0 ? raw : raw.substring(0, i);
    final String data = i < 0 ? '' : raw.substring(i + 1);
    switch (type) {
      case 'path':
        Beacon.fire('portal_spa_route');
        Beacon.tag('portal_last_path', data);
        if (_depositRx.hasMatch(data)) {
          Beacon.fire('portal_cashier_page');
          Beacon.tag('reached_cashier', 'true');
        }
        _trackAuthPage(data);
        break;
      case 'deposit_click':
        Beacon.fire('portal_deposit_click');
        Beacon.tag('deposit_intent', 'true');
        if (data.isNotEmpty) Beacon.tag('deposit_label', data);
        break;
      case 'register_click':
        Beacon.fire('portal_register_click');
        Beacon.tag('register_intent', 'true');
        break;
      case 'login_click':
        Beacon.fire('portal_login_click');
        Beacon.tag('login_intent', 'true');
        break;
      case 'auth_submit':
        if (data == 'register') {
          Beacon.fire('portal_register_submit');
          Beacon.tag('attempted_register', 'true');
        } else {
          Beacon.fire('portal_login_submit');
          Beacon.tag('attempted_login', 'true');
        }
        break;
      case 'form_submit':
        Beacon.fire('portal_form_submit');
        break;
    }
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseSub?.cancel();
    _offlineDebounce?.cancel();
    widget.pushCourier.onLive = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _back();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Reserve space for the display-cutout AND the (always-drawn
            // but transparent) navigation bar. Uses `viewPadding` — not
            // `padding` — so the raw system insets do NOT shrink when the
            // IME opens, keeping the WebView frame stable and defeating
            // the 3-button-navigation jump-on-focus bug.
            Padding(
              padding: MediaQuery.viewPaddingOf(context),
              child: WebViewWidget(controller: _web),
            ),
            if (_spinner && !landscape)
              const ColoredBox(
                color: Color(0x80000000),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Color(0xFFFFD54F)),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
