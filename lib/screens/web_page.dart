import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../config.dart';
import '../downloader.dart';
import '../link_policy.dart';
import '../widgets/common.dart';

/// A full screen for a website page (quiz, certificate PDF, printed copy
/// order, password change). The learner is signed in automatically.
class WebPageScreen extends StatelessWidget {
  const WebPageScreen({super.key, required this.title, required this.path});
  final String title;
  final String path;

  static Future<void> open(BuildContext context, String title, String path) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => WebPageScreen(title: title, path: path)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(title),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(top: false, child: WebPageView(path: path)),
    );
  }
}

/// The signed-in web view itself; also used inside the Help tab.
class WebPageView extends StatefulWidget {
  const WebPageView({super.key, required this.path, this.handleBack = true});
  final String path;

  /// Android back steps back through web pages first. Off inside tabs,
  /// where the bottom bar handles back.
  final bool handleBack;

  @override
  State<WebPageView> createState() => _WebPageViewState();
}

class _WebPageViewState extends State<WebPageView> {
  InAppWebViewController? _web;
  String? _startUrl;
  String? _error;
  double _progress = 0;
  bool _downloading = false;

  bool get _isIOS => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  Future<void> _begin() async {
    setState(() {
      _error = null;
      _startUrl = null;
    });
    try {
      final url = await Api.instance.webSession(widget.path);
      if (mounted) setState(() => _startUrl = url);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openExternal(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      _toast('Couldn\'t open that link.');
    }
  }

  Future<NavigationActionPolicy> _onNavigate(
      InAppWebViewController c, NavigationAction action) async {
    final uri = action.request.url;
    if (uri == null || !action.isForMainFrame) return NavigationActionPolicy.ALLOW;
    final userClick = _isIOS
        ? action.navigationType == NavigationType.LINK_ACTIVATED
        : (action.hasGesture ?? false) && !(action.isRedirect ?? false);
    switch (classifyLink(uri, userClick: userClick)) {
      case LinkAction.allow:
        return NavigationActionPolicy.ALLOW;
      case LinkAction.external:
        await _openExternal(uri);
        return NavigationActionPolicy.CANCEL;
      case LinkAction.blocked:
        _toast('That page isn\'t available in the app.');
        return NavigationActionPolicy.CANCEL;
    }
  }

  Future<void> _onDownload(InAppWebViewController c, DownloadStartRequest r) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    final problem = await downloadAndOpen(c, r);
    if (!mounted) return;
    setState(() => _downloading = false);
    if (problem != null) _toast(problem);
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return ErrorView(_error!, onRetry: _begin);
    if (_startUrl == null) return const LoadingView();

    final page = Stack(children: _layers());
    if (!widget.handleBack) return page;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        final web = _web;
        if (web != null && await web.canGoBack()) {
          await web.goBack();
        } else {
          nav.pop();
        }
      },
      child: page,
    );
  }

  List<Widget> _layers() {
    final styleScript = '(function(){var s=document.createElement("style");'
        's.textContent=${jsonEncode(AppConfig.hideChromeCss)};'
        '(document.head||document.documentElement).appendChild(s);'
        'document.documentElement.classList.add("iq-app");})();';
    return [
        InAppWebView(
          initialUrlRequest: URLRequest(url: WebUri(_startUrl!)),
          initialSettings: InAppWebViewSettings(
            applicationNameForUserAgent: AppConfig.userAgentTag,
            useShouldOverrideUrlLoading: true,
            useOnDownloadStart: true,
            mediaPlaybackRequiresUserGesture: false,
            allowsInlineMediaPlayback: true,
            iframeAllowFullscreen: true,
            thirdPartyCookiesEnabled: true,
            supportZoom: false,
            isInspectable: kDebugMode,
          ),
          initialUserScripts: UnmodifiableListView<UserScript>([
            UserScript(
              source: styleScript,
              injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
            ),
            UserScript(
              source: AppConfig.quizCleanupJs,
              injectionTime: UserScriptInjectionTime.AT_DOCUMENT_END,
            ),
          ]),
          onWebViewCreated: (c) => _web = c,
          shouldOverrideUrlLoading: _onNavigate,
          // ignore: deprecated_member_use
          onDownloadStartRequest: _onDownload,
          onProgressChanged: (c, p) {
            if (mounted) setState(() => _progress = p / 100);
          },
          onReceivedError: (c, request, error) {
            if (!(request.isForMainFrame ?? false)) return;
            if (error.type == WebResourceErrorType.CANCELLED) return;
            if (mounted) {
              setState(() => _error =
                  'You\'re offline. Check your connection and try again.');
            }
          },
        ),
        if (_progress < 1)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: LinearProgressIndicator(
                value: _progress, minHeight: 2, color: Brand.teal),
          ),
        if (_downloading)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Material(
              elevation: 4,
              borderRadius: BorderRadius.circular(12),
              color: Brand.navy,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(children: [
                  SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                  SizedBox(width: 12),
                  Text('Downloading…', style: TextStyle(color: Colors.white)),
                ]),
              ),
            ),
          ),
    ];
  }
}
