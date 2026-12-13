import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../api.dart';
import '../config.dart';
import '../widgets/common.dart';
import 'web_page.dart';

/// Unread team replies, for the badge on the Help tab.
class HelpUnread extends ChangeNotifier {
  HelpUnread._();
  static final HelpUnread instance = HelpUnread._();
  int count = 0;

  Future<void> refresh() async {
    try {
      final n = await Api.instance.helpUnread();
      if (n != count) {
        count = n;
        notifyListeners();
      }
    } catch (_) {}
  }
}

const _topics = [
  ('access', 'Course access', Icons.lock_open_rounded),
  ('certificates', 'Certificates', Icons.workspace_premium_outlined),
  ('payments', 'Payments', Icons.credit_card_rounded),
  ('teams', 'Teams & seats', Icons.groups_outlined),
  ('technical', 'Technical problem', Icons.build_outlined),
  ('other', 'Something else', Icons.chat_bubble_outline_rounded),
];

(String, Color, Color) _statusLook(String? status) => switch (status) {
      'resolved' => ('Resolved', Brand.muted, const Color(0xFFE9ECF2)),
      'replied' => ('Replied', Brand.teal, Brand.mintSoft),
      _ => ('Waiting for us', Brand.gold, Brand.goldSoft),
    };

String _when(dynamic seconds) {
  if (seconds is! num || seconds <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(seconds.toInt() * 1000);
  final now = DateTime.now();
  if (d.year == now.year && d.month == now.month && d.day == now.day) {
    return '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
  return formatDate(seconds).replaceAll(' ${now.year}', '');
}

/// Help & support tab: the learner's requests.
class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  List<Json>? _requests;
  String? _error;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _error = null);
    try {
      final data = await Api.instance.helpRequests();
      if (!mounted) return;
      setState(() => _requests = (data['requests'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList());
      HelpUnread.instance.refresh();
    } on ApiException catch (e) {
      if (mounted && !quiet) setState(() => _error = e.message);
    }
  }

  Future<void> _open(int id) async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => HelpThreadScreen(requestId: id)));
    _load(quiet: true);
  }

  Future<void> _new() async {
    final id = await Navigator.of(context)
        .push<int>(MaterialPageRoute(builder: (_) => const NewHelpRequestScreen()));
    await _load(quiet: true);
    if (id != null && mounted) _open(id);
  }

  @override
  Widget build(BuildContext context) {
    final list = _requests;
    final open = list?.where((r) => r['status'] != 'resolved').toList() ?? [];
    final done = list?.where((r) => r['status'] == 'resolved').toList() ?? [];

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: Brand.teal,
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: [
          const Text('Help & support',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          const Text('Ask us anything about your courses, certificates or account.',
              style: TextStyle(color: Brand.muted, fontSize: 15, height: 1.4)),
          const SizedBox(height: 16),
          PrimaryButton('New request', icon: Icons.add_rounded, onPressed: _new),
          const SizedBox(height: 8),
          if (list == null)
            SizedBox(
              height: 300,
              child: _error != null ? ErrorView(_error!, onRetry: _load) : const LoadingView(),
            )
          else if (list.isEmpty)
            const SizedBox(
              height: 260,
              child: MessageView(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'No requests yet',
                text: 'Start a request and our team will reply here.',
              ),
            )
          else ...[
            if (open.isNotEmpty) ...[
              SectionLabel('Open · ${open.length}'),
              for (final r in open) _RequestTile(r, onTap: () => _open((r['id'] as num).toInt())),
            ],
            if (done.isNotEmpty) ...[
              const SectionLabel('Resolved'),
              for (final r in done) _RequestTile(r, onTap: () => _open((r['id'] as num).toInt())),
            ],
          ],
          const SizedBox(height: 16),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Brand.teal),
            onPressed: () => WebPageScreen.open(context, 'FAQs', '/frequently-asked-questions/'),
            icon: const Icon(Icons.menu_book_outlined, size: 20),
            label: const Text('Read the FAQs', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile(this.r, {required this.onTap});
  final Json r;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = _statusLook(r['status'] as String?);
    final unread = r['unread'] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (unread) ...[
              Container(
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(color: Color(0xFFE5484D), shape: BoxShape.circle)),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(r['subject'] as String? ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 16,
                      height: 1.3,
                      fontWeight: unread ? FontWeight.w700 : FontWeight.w600)),
            ),
            const SizedBox(width: 8),
            Text(_when(r['last_at']), style: const TextStyle(fontSize: 12, color: Brand.muted)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Text(
                  [r['topic_label'], r['course']]
                      .whereType<String>()
                      .where((s) => s.isNotEmpty)
                      .join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: Brand.muted)),
            ),
            Pill(label, color: fg, bg: bg),
          ]),
        ]),
      ),
    );
  }
}

/// Start a request: pick a topic, write the message.
class NewHelpRequestScreen extends StatefulWidget {
  const NewHelpRequestScreen({super.key});

  @override
  State<NewHelpRequestScreen> createState() => _NewHelpRequestScreenState();
}

class _NewHelpRequestScreenState extends State<NewHelpRequestScreen> {
  String? _topic;
  final _text = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_topic == null) return _toast('Pick what you need help with.');
    if (_text.text.trim().isEmpty) {
      return _toast('Please write a message so we know how to help.');
    }
    setState(() => _sending = true);
    try {
      final res = await Api.instance.helpCreate(_topic!, _text.text.trim());
      final id = (res['id'] as num?)?.toInt() ??
          ((res['request'] is Map) ? ((res['request'] as Map)['id'] as num?)?.toInt() : null);
      if (mounted) Navigator.of(context).pop(id);
    } on ApiException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Brand.bg,
      appBar: AppBar(title: const Text('New request'), backgroundColor: Brand.bg),
      body: ListView(padding: EdgeInsets.fromLTRB(20, 8, 20, bottomGap(context, 32)), children: [
        const Text('What do you need help with?',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (key, label, icon) in _topics)
            ChoiceChip(
              avatar: Icon(icon, size: 18, color: _topic == key ? Colors.white : Brand.teal),
              label: Text(label),
              selected: _topic == key,
              showCheckmark: false,
              onSelected: (_) => setState(() => _topic = key),
              selectedColor: Brand.teal,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: _topic == key ? Colors.white : Brand.navy),
              side: BorderSide(
                  color: _topic == key ? Brand.teal : Brand.border, width: 1.5),
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            ),
        ]),
        const SizedBox(height: 22),
        const Text('Your message', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        TextField(
          controller: _text,
          minLines: 5,
          maxLines: 10,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Tell us what\'s happening, and which course if it\'s about one.',
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Brand.border, width: 1.5)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Brand.border, width: 1.5)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Brand.teal, width: 2)),
          ),
        ),
        const SizedBox(height: 18),
        PrimaryButton('Send request',
            icon: Icons.send_rounded, busy: _sending, onPressed: _send),
        const SizedBox(height: 10),
        const Text('Our team replies here. You\'ll see a red dot on Help when we do.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Brand.muted, fontSize: 13, height: 1.4)),
      ]),
    );
  }
}

/// One request: the conversation and a reply box.
class HelpThreadScreen extends StatefulWidget {
  const HelpThreadScreen({super.key, required this.requestId});
  final int requestId;

  @override
  State<HelpThreadScreen> createState() => _HelpThreadScreenState();
}

class _HelpThreadScreenState extends State<HelpThreadScreen> {
  Json? _data;
  String? _error;
  Timer? _poll;
  final _text = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;
  bool _hideSorted = false;
  int _lastCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(const Duration(seconds: 8), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _poll?.cancel();
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<Json> get _messages => ((_data?['messages'] as List?) ?? [])
      .map((e) => Map<String, dynamic>.from(e as Map))
      .where((m) => m['note'] != true)
      .toList();

  Future<void> _load({bool quiet = false}) async {
    try {
      final data = await Api.instance.helpRequest(widget.requestId);
      if (!mounted) return;
      setState(() => _data = data);
      final n = _messages.length;
      if (n != _lastCount) {
        _lastCount = n;
        _toBottom();
      }
      HelpUnread.instance.refresh();
    } on ApiException catch (e) {
      if (mounted && !quiet) setState(() => _error = e.message);
    }
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await Api.instance.helpReply(widget.requestId, text);
      _text.clear();
      await _load(quiet: true);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _resolve() async {
    try {
      await Api.instance.helpStatus(widget.requestId, true);
      await _load(quiet: true);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _error != null ? ErrorView(_error!, onRetry: _load) : const LoadingView(),
      );
    }
    final status = data['status'] as String?;
    final (label, fg, bg) = _statusLook(status);
    final messages = _messages;
    final showSorted = status == 'replied' && !_hideSorted;

    return Scaffold(
      backgroundColor: Brand.bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        titleSpacing: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(data['subject'] as String? ?? 'Request',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(data['topic_label'] as String? ?? '',
              style: const TextStyle(fontSize: 12, color: Brand.muted)),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(child: Pill(label, color: fg, bg: bg)),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            children: [
              for (final m in messages) _Bubble(m),
              if (showSorted)
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: Colors.white, borderRadius: BorderRadius.circular(16)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Is this sorted?',
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: Brand.teal),
                          onPressed: _resolve,
                          child: const Text('Yes, resolve'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: Brand.teal),
                          onPressed: () => setState(() => _hideSorted = true),
                          child: const Text('Not yet'),
                        ),
                      ),
                    ]),
                  ]),
                ),
            ],
          ),
        ),
        Container(
          color: Colors.white,
          padding: EdgeInsets.fromLTRB(
              12, 8, 8, MediaQuery.of(context).viewInsets.bottom > 0 ? 8 : bottomGap(context, 8)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (status == 'resolved')
              const Padding(
                padding: EdgeInsets.only(bottom: 6),
                child: Text('Replying reopens this request.',
                    style: TextStyle(fontSize: 12, color: Brand.muted)),
              ),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: 'Write a reply…',
                    filled: true,
                    fillColor: Brand.bg,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              IconButton.filled(
                style: IconButton.styleFrom(
                    backgroundColor: Brand.teal, minimumSize: const Size(46, 46)),
                tooltip: 'Send',
                onPressed: _sending ? null : _send,
                icon: _sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final Json m;

  @override
  Widget build(BuildContext context) {
    final text = m['text'] as String? ?? '';
    if (m['system'] == true) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: Pill('$text · ${_when(m['time'])}',
              color: Brand.muted, bg: const Color(0xFFE9ECF2)),
        ),
      );
    }
    final mine = m['staff'] != true;
    final files = (m['files'] as List?) ?? const [];
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: mine ? Brand.teal : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(mine ? 18 : 4),
            bottomRight: Radius.circular(mine ? 4 : 18),
          ),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (!mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(m['name'] as String? ?? 'IQ Training',
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700, color: Brand.teal)),
            ),
          Text(text,
              style: TextStyle(
                  fontSize: 15.5, height: 1.4, color: mine ? Colors.white : Brand.navy)),
          if (files.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                  '${files.length} attachment${files.length == 1 ? '' : 's'} · view on the website',
                  style: TextStyle(
                      fontSize: 12, color: mine ? Colors.white70 : Brand.muted)),
            ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.bottomRight,
            child: Text(_when(m['time']),
                style: TextStyle(fontSize: 11, color: mine ? Colors.white70 : Brand.muted)),
          ),
        ]),
      ),
    );
  }
}
