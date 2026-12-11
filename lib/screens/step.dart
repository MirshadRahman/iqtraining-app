import 'dart:async';
import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api.dart';
import '../config.dart';
import '../courses_model.dart';
import '../link_policy.dart';
import '../widgets/common.dart';
import 'web_page.dart';

/// One lesson, topic or quiz.
class StepScreen extends StatefulWidget {
  const StepScreen({super.key, required this.courseId, required this.stepId});
  final int courseId;
  final int stepId;

  static Future<void> open(BuildContext context,
          {required int courseId, required int stepId}) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => StepScreen(courseId: courseId, stepId: stepId)));

  @override
  State<StepScreen> createState() => _StepScreenState();
}

class _StepScreenState extends State<StepScreen> {
  Json? _data;
  String? _error;
  bool _completing = false;

  Json get _step => Map<String, dynamic>.from(_data!['step'] as Map);
  Json? _neighbour(String key) =>
      _data?[key] == null ? null : Map<String, dynamic>.from(_data![key] as Map);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await Api.instance.step(widget.stepId, widget.courseId);
      if (mounted) setState(() => _data = data);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  void _go(Json? step) {
    if (step == null) return;
    if (step['locked'] == true) {
      _toast(step['available_from'] != null
          ? 'This opens on ${formatDate(step['available_from'])}.'
          : 'Mark this step complete first.');
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => StepScreen(
            courseId: widget.courseId, stepId: (step['id'] as num).toInt())));
  }

  Future<void> _complete() async {
    setState(() => _completing = true);
    try {
      final res = await Api.instance.complete(widget.stepId, widget.courseId);
      CoursesModel.instance.load();
      if (!mounted) return;
      if (res['course_completed'] == true) {
        await _celebrate();
        return;
      }
      final next = res['next'] == null ? null : Map<String, dynamic>.from(res['next'] as Map);
      if (next != null && next['locked'] != true) {
        _go(next);
      } else {
        await _load();
      }
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _completing = false);
    }
  }

  Future<void> _celebrate() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.workspace_premium_rounded, color: Brand.gold, size: 48),
        title: const Text('Course complete'),
        content: Text(
            'Well done. You\'ve finished ${_data?['course_title'] ?? 'this course'}. '
            'Your certificate is in the Certificates tab.',
            textAlign: TextAlign.center),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    if (_data == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(),
        body: _error != null ? ErrorView(_error!, onRetry: _load) : const LoadingView(),
      );
    }
    final step = _step;
    final pos = (step['position'] as num?)?.toInt() ?? 0;
    final total = (step['steps_total'] as num?)?.toInt() ?? 0;
    final isQuiz = step['type'] == 'quiz';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${_data!['course_title']} · Step $pos of $total',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Brand.muted)),
          const SizedBox(height: 6),
          ProgressLine(total == 0 ? 0 : (pos * 100 ~/ total)),
        ]),
        actions: const [SizedBox(width: 16)],
      ),
      body: isQuiz ? _QuizIntro(step: step, onReturn: _load) : _lesson(step),
      bottomNavigationBar: _bottom(step, isQuiz),
    );
  }

  Widget _lesson(Json step) {
    final audio = step['audio'] as String?;
    final showAudio = audio != null && _data!['read_aloud'] == true;
    return Column(children: [
      if (showAudio)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: _ListenBar(url: audio, minutes: step['minutes']),
        ),
      if (step['blocked_reason'] != null)
        Container(
          width: double.infinity,
          margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: Brand.goldSoft, borderRadius: BorderRadius.circular(12)),
          child: Text(step['blocked_reason'] as String,
              style: const TextStyle(color: Brand.gold, fontWeight: FontWeight.w700)),
        ),
      Expanded(
        child: _LessonContent(
          key: ValueKey(step['id']),
          title: step['title'] as String? ?? '',
          html: step['html'] as String? ?? '',
          video: step['video'] as String?,
          webPath: step['web_path'] as String?,
        ),
      ),
    ]);
  }

  Widget _bottom(Json step, bool isQuiz) {
    final prev = _neighbour('prev');
    final next = _neighbour('next');
    final done = step['complete'] == true;
    final canComplete = step['can_complete'] == true;

    Widget side(String label, Json? target) => Expanded(
          child: SizedBox(
            height: 50,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Brand.navy,
                side: const BorderSide(color: Brand.border, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
              ),
              onPressed: target == null ? null : () => _go(target),
              child: Text(label, maxLines: 1),
            ),
          ),
        );

    Widget middle;
    if (isQuiz) {
      middle = const SizedBox.shrink();
    } else if (done) {
      middle = Expanded(
        flex: 13,
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: Brand.mintSoft, borderRadius: BorderRadius.circular(14)),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.check_circle_rounded, color: Brand.teal, size: 20),
            SizedBox(width: 6),
            Text('Completed',
                style: TextStyle(color: Brand.teal, fontWeight: FontWeight.w700, fontSize: 15)),
          ]),
        ),
      );
    } else {
      middle = Expanded(
        flex: 13,
        child: SizedBox(
          height: 50,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Brand.teal,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            onPressed: (!canComplete || _completing) ? null : _complete,
            icon: _completing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.check_rounded, size: 20),
            label: const Text('Mark complete', maxLines: 1),
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
          color: Colors.white, border: Border(top: BorderSide(color: Brand.line))),
      padding: EdgeInsets.fromLTRB(14, 10, 14, 10 + MediaQuery.of(context).padding.bottom),
      child: Row(children: [
        side('Previous', prev),
        if (!isQuiz) const SizedBox(width: 8),
        middle,
        const SizedBox(width: 8),
        side('Next', (done || isQuiz) ? next : (next?['locked'] == true ? null : next)),
      ]),
    );
  }
}

/// Quiz steps open LearnDash's own quiz page, already signed in.
class _QuizIntro extends StatelessWidget {
  const _QuizIntro({required this.step, required this.onReturn});
  final Json step;
  final Future<void> Function() onReturn;

  @override
  Widget build(BuildContext context) {
    final done = step['complete'] == true;
    return ListView(padding: const EdgeInsets.all(24), children: [
      const SizedBox(height: 24),
      Center(
        child: Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
              color: done ? Brand.mintSoft : Brand.goldSoft, shape: BoxShape.circle),
          child: Icon(done ? Icons.check_rounded : Icons.quiz_outlined,
              size: 40, color: done ? Brand.teal : Brand.gold),
        ),
      ),
      const SizedBox(height: 20),
      Text(step['title'] as String? ?? 'Quiz',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.2)),
      const SizedBox(height: 10),
      Text(
          done
              ? 'You\'ve passed this quiz. You can take it again to review your answers.'
              : 'Answer the questions to finish this part of the course. '
                  'Your result is saved as soon as you submit.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Brand.muted, fontSize: 16, height: 1.45)),
      const SizedBox(height: 28),
      PrimaryButton(
        done ? 'Review quiz' : 'Start quiz',
        icon: Icons.play_arrow_rounded,
        onPressed: () async {
          await WebPageScreen.open(context, step['title'] as String? ?? 'Quiz',
              step['web_path'] as String? ?? '/user-dashboard/my-courses/');
          await onReturn();
          CoursesModel.instance.load();
        },
      ),
    ]);
  }
}

/// Plays the lesson's pre-generated read-aloud MP3.
class _ListenBar extends StatefulWidget {
  const _ListenBar({required this.url, this.minutes});
  final String url;
  final dynamic minutes;

  @override
  State<_ListenBar> createState() => _ListenBarState();
}

class _ListenBarState extends State<_ListenBar> {
  final _player = AudioPlayer();
  PlayerState _state = PlayerState.stopped;
  Duration _pos = Duration.zero;
  Duration _len = Duration.zero;
  double _speed = 1;
  final _subs = <StreamSubscription<dynamic>>[];

  @override
  void initState() {
    super.initState();
    _subs.add(_player.onPlayerStateChanged.listen((s) => setState(() => _state = s)));
    _subs.add(_player.onPositionChanged.listen((p) => setState(() => _pos = p)));
    _subs.add(_player.onDurationChanged.listen((d) => setState(() => _len = d)));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_state == PlayerState.playing) {
        await _player.pause();
      } else if (_state == PlayerState.paused) {
        await _player.resume();
      } else {
        await _player.play(UrlSource(widget.url));
        await _player.setPlaybackRate(_speed);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Couldn\'t play the audio. Please try again.')));
      }
    }
  }

  Future<void> _nextSpeed() async {
    const speeds = [1.0, 1.25, 1.5, 0.75];
    final i = speeds.indexOf(_speed);
    setState(() => _speed = speeds[(i + 1) % speeds.length]);
    await _player.setPlaybackRate(_speed);
  }

  String _fmt(Duration d) =>
      '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final playing = _state == PlayerState.playing;
    final started = _len > Duration.zero;
    final speedLabel = _speed == _speed.roundToDouble()
        ? '${_speed.toInt()}x'
        : '${_speed}x';
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
      decoration:
          BoxDecoration(color: Brand.mintSoft, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        IconButton.filled(
          style: IconButton.styleFrom(backgroundColor: Brand.teal),
          tooltip: playing ? 'Pause' : 'Listen to this lesson',
          onPressed: _toggle,
          icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.white),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: started
              ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
                      overlayShape: SliderComponentShape.noOverlay,
                    ),
                    child: Slider(
                      value: _pos.inMilliseconds
                          .clamp(0, _len.inMilliseconds)
                          .toDouble(),
                      max: _len.inMilliseconds.toDouble(),
                      activeColor: Brand.teal,
                      inactiveColor: const Color(0xFFB9DCD5),
                      onChanged: (v) =>
                          _player.seek(Duration(milliseconds: v.toInt())),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('${_fmt(_pos)} / ${_fmt(_len)}',
                      style: const TextStyle(fontSize: 12, color: Brand.muted)),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Listen to this lesson',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  Text(
                      widget.minutes != null
                          ? 'About ${widget.minutes} min · natural voice'
                          : 'Natural voice',
                      style: const TextStyle(fontSize: 12, color: Brand.muted)),
                ]),
        ),
        const SizedBox(width: 8),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            foregroundColor: Brand.navy,
            backgroundColor: Colors.white,
            minimumSize: const Size(52, 40),
            padding: EdgeInsets.zero,
            side: const BorderSide(color: Color(0xFFB9DCD5), width: 1.5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          onPressed: _nextSpeed,
          child: Text(speedLabel, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

/// The lesson's text, images and video, styled for the app.
class _LessonContent extends StatelessWidget {
  const _LessonContent(
      {super.key, required this.title, required this.html, this.video, this.webPath});
  final String title;
  final String html;
  final String? video;
  final String? webPath;

  static String _esc(String s) => const HtmlEscape().convert(s);

  static String? _videoEmbed(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    final s = v.trim();
    if (s.startsWith('<')) return s;
    final uri = Uri.tryParse(s);
    if (uri == null) return null;
    final host = uri.host.toLowerCase();
    String? yt;
    if (host.contains('youtu.be')) {
      yt = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
    } else if (host.contains('youtube')) {
      yt = uri.queryParameters['v'] ??
          (uri.pathSegments.length > 1 ? uri.pathSegments[1] : null);
    }
    if (yt != null) {
      return '<iframe src="https://www.youtube.com/embed/${Uri.encodeComponent(yt)}'
          '?playsinline=1&rel=0" allow="autoplay; fullscreen; encrypted-media" '
          'allowfullscreen></iframe>';
    }
    if (host.contains('vimeo.com')) {
      final id = uri.pathSegments.lastWhere((p) => RegExp(r'^\d+$').hasMatch(p),
          orElse: () => '');
      if (id.isNotEmpty) {
        return '<iframe src="https://player.vimeo.com/video/$id" '
            'allow="autoplay; fullscreen" allowfullscreen></iframe>';
      }
    }
    return '<video controls playsinline preload="metadata" src="${_esc(s)}"></video>';
  }

  String _page() {
    final video = _videoEmbed(this.video);
    final body = html.trim().isEmpty && video == null
        ? '<p class="empty">This lesson is best viewed on the website.</p>'
            '<p><a class="btn" href="${AppConfig.baseUrl}${webPath ?? ''}">Open lesson</a></p>'
        : html;
    return '''<!doctype html><html lang="en"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Atkinson+Hyperlegible:wght@400;700&display=swap" rel="stylesheet">
<style>
html{-webkit-text-size-adjust:100%}
body{margin:0;padding:8px 20px 40px;font-family:'Atkinson Hyperlegible',system-ui,sans-serif;color:#182449;font-size:17px;line-height:1.6;word-wrap:break-word}
h1.t{font-size:24px;line-height:1.25;margin:8px 0 16px}
h2{font-size:21px;line-height:1.3;margin:28px 0 8px}h3,h4{font-size:18px;margin:22px 0 6px}
p{margin:0 0 14px}ul,ol{padding-left:22px;margin:0 0 14px}li{margin:4px 0}
img{max-width:100%;height:auto;border-radius:12px}
figure{margin:16px 0}figcaption{font-size:14px;color:#5A6478}
iframe,video{width:100%;aspect-ratio:16/9;height:auto;border:0;border-radius:14px;background:#000;display:block;margin:0 0 18px}
table{border-collapse:collapse;display:block;overflow-x:auto;max-width:100%;margin:0 0 16px}
td,th{border:1px solid #E3E7EF;padding:8px 10px;text-align:left;vertical-align:top}
blockquote{margin:16px 0;padding:12px 16px;border-radius:12px;background:#E6F3F0}
a{color:#347B7B;font-weight:700}
.btn{display:inline-block;background:#347B7B;color:#fff;text-decoration:none;padding:12px 20px;border-radius:12px}
.empty{color:#5A6478}
.wp-block-buttons .wp-block-button__link{background:#347B7B;color:#fff;border-radius:12px}
</style></head><body>
<h1 class="t">${_esc(title)}</h1>
${video ?? ''}
$body
</body></html>''';
  }

  @override
  Widget build(BuildContext context) {
    final isIOS = defaultTargetPlatform == TargetPlatform.iOS;
    return InAppWebView(
      initialData: InAppWebViewInitialData(
        data: _page(),
        baseUrl: WebUri('${AppConfig.baseUrl}/'),
      ),
      initialSettings: InAppWebViewSettings(
        applicationNameForUserAgent: AppConfig.userAgentTag,
        useShouldOverrideUrlLoading: true,
        mediaPlaybackRequiresUserGesture: false,
        allowsInlineMediaPlayback: true,
        iframeAllowFullscreen: true,
        supportZoom: false,
        transparentBackground: true,
        isInspectable: kDebugMode,
      ),
      shouldOverrideUrlLoading: (controller, action) async {
        final uri = action.request.url;
        if (uri == null || !action.isForMainFrame) return NavigationActionPolicy.ALLOW;
        final tapped = isIOS
            ? action.navigationType == NavigationType.LINK_ACTIVATED
            : (action.hasGesture ?? false);
        if (!tapped) return NavigationActionPolicy.ALLOW;
        if (isInternalHost(uri.host) && !isBlockedPath(uri)) {
          if (context.mounted) {
            WebPageScreen.open(context, 'IQ Training',
                uri.path + (uri.hasQuery ? '?${uri.query}' : ''));
          }
        } else if (!isInternalHost(uri.host)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
        return NavigationActionPolicy.CANCEL;
      },
    );
  }
}
