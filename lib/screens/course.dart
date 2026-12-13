import 'package:flutter/material.dart';

import '../api.dart';
import '../config.dart';
import '../courses_model.dart';
import '../widgets/common.dart';
import 'step.dart';

class CourseScreen extends StatefulWidget {
  const CourseScreen({super.key, required this.courseId, this.summary});
  final int courseId;
  final Map<String, dynamic>? summary;

  static Future<void> open(BuildContext context, Map<String, dynamic> course) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => CourseScreen(
              courseId: (course['id'] as num).toInt(), summary: course)));

  @override
  State<CourseScreen> createState() => _CourseScreenState();
}

class _CourseScreenState extends State<CourseScreen> {
  Json? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    // Progress changed somewhere (step completed, quiz passed): refresh.
    CoursesModel.instance.addListener(_onProgress);
  }

  @override
  void dispose() {
    CoursesModel.instance.removeListener(_onProgress);
    super.dispose();
  }

  bool _wasLoading = false;
  void _onProgress() {
    final loading = CoursesModel.instance.loading;
    if (_wasLoading && !loading && mounted) _load();
    _wasLoading = loading;
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final data = await Api.instance.course(widget.courseId);
      if (mounted) setState(() => _data = data);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Map<String, dynamic> get _course =>
      Map<String, dynamic>.from((_data?['course'] ?? widget.summary ?? {}) as Map);

  List<Map<String, dynamic>> _list(String key) =>
      ((_data?[key] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  /// First step the learner can open that isn't complete yet.
  Map<String, dynamic>? get _nextStep {
    for (final lesson in _list('lessons')) {
      if (lesson['locked'] == true) return null;
      if (lesson['complete'] != true &&
          ((lesson['children'] as List?)?.isEmpty ?? true)) {
        return lesson;
      }
      for (final c in (lesson['children'] as List? ?? [])) {
        final child = Map<String, dynamic>.from(c as Map);
        if (child['complete'] != true && child['locked'] != true) return child;
      }
      if (lesson['complete'] != true) return lesson;
    }
    for (final q in _list('quizzes')) {
      if (q['complete'] != true && q['locked'] != true) return q;
    }
    return null;
  }

  Future<void> _openStep(Map<String, dynamic> step) async {
    if (step['locked'] == true) {
      final from = step['available_from'];
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
            content: Text(from != null
                ? 'This opens on ${formatDate(from)}.'
                : 'Finish the earlier steps first.')));
      return;
    }
    await StepScreen.open(context,
        courseId: widget.courseId, stepId: (step['id'] as num).toInt());
    if (!mounted) return;
    _load();
    CoursesModel.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    final course = _course;
    final pct = (course['percentage'] as num?)?.toInt() ?? 0;
    final next = _nextStep;
    final top = MediaQuery.of(context).padding.top;

    return Scaffold(
      backgroundColor: Brand.bg,
      body: StatusBarScrim(
        child: RefreshIndicator(
        color: Brand.teal,
        onRefresh: _load,
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Container(
              decoration: BoxDecoration(
                color: Brand.navy,
                image: course['image'] != null
                    ? DecorationImage(
                        image: NetworkImage(course['image'] as String),
                        fit: BoxFit.cover,
                        colorFilter: ColorFilter.mode(
                            Brand.navy.withValues(alpha: .82), BlendMode.srcOver),
                      )
                    : null,
              ),
              padding: EdgeInsets.fromLTRB(20, top + 8, 20, 22),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: 'Back',
                  style: IconButton.styleFrom(backgroundColor: Colors.white24),
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                ),
                const SizedBox(height: 12),
                Text(course['title'] as String? ?? '',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        height: 1.15)),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(child: ProgressLine(pct, light: true)),
                  const SizedBox(width: 10),
                  Text(
                      course['total'] != null && (course['total'] as num) > 0
                          ? '${course['completed']} of ${course['total']} steps'
                          : '$pct%',
                      style: const TextStyle(
                          color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700)),
                ]),
              ]),
            ),
          ),
          ..._outline(),
          SliverToBoxAdapter(child: SizedBox(height: 24 + MediaQuery.of(context).padding.bottom)),
        ]),
      ),
      ),
      bottomNavigationBar: (_data == null || next == null)
          ? null
          : Container(
              color: Colors.white,
              padding: EdgeInsets.fromLTRB(
                  20, 12, 20, 12 + MediaQuery.of(context).padding.bottom),
              child: PrimaryButton(
                pct == 0 ? 'Start course' : 'Resume',
                icon: Icons.play_arrow_rounded,
                onPressed: () => _openStep(next),
              ),
            ),
    );
  }

  List<Widget> _outline() {
    if (_data == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _error != null ? ErrorView(_error!, onRetry: _load) : const LoadingView(),
        ),
      ];
    }
    final lessons = _list('lessons');
    final quizzes = _list('quizzes');
    if (lessons.isEmpty && quizzes.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: MessageView(
              icon: Icons.menu_book_outlined, title: 'This course has no lessons yet'),
        ),
      ];
    }
    final rows = <Widget>[];
    for (var i = 0; i < lessons.length; i++) {
      final lesson = lessons[i];
      rows.add(SectionLabel('Lesson ${i + 1}'));
      rows.add(_StepRow(step: lesson, onTap: () => _openStep(lesson), bold: true));
      for (final c in (lesson['children'] as List? ?? [])) {
        final child = Map<String, dynamic>.from(c as Map);
        rows.add(Padding(
          padding: const EdgeInsets.only(left: 18),
          child: _StepRow(step: child, onTap: () => _openStep(child)),
        ));
      }
    }
    if (quizzes.isNotEmpty) {
      rows.add(const SectionLabel('Final assessment'));
      for (final q in quizzes) {
        rows.add(_StepRow(step: q, onTap: () => _openStep(q), bold: true));
      }
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        sliver: SliverList(delegate: SliverChildListDelegate(rows)),
      ),
    ];
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.onTap, this.bold = false});
  final Map<String, dynamic> step;
  final VoidCallback onTap;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final done = step['complete'] == true;
    final locked = step['locked'] == true;
    final type = step['type'] as String? ?? 'lesson';
    final kind = switch (type) { 'topic' => 'Topic', 'quiz' => 'Quiz', _ => 'Lesson' };

    final Widget badge;
    if (done) {
      badge = Container(
        width: 28,
        height: 28,
        decoration: const BoxDecoration(color: Brand.teal, shape: BoxShape.circle),
        child: const Icon(Icons.check_rounded, size: 18, color: Colors.white),
      );
    } else if (locked) {
      badge = Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
            shape: BoxShape.circle, border: Border.all(color: Brand.border, width: 2)),
        child: const Icon(Icons.lock_outline_rounded, size: 14, color: Brand.grey),
      );
    } else {
      badge = Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
            shape: BoxShape.circle, border: Border.all(color: Brand.teal, width: 2.5)),
        child: Icon(type == 'quiz' ? Icons.quiz_outlined : Icons.play_arrow_rounded,
            size: 14, color: Brand.teal),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          child: Row(children: [
            badge,
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(step['title'] as String? ?? '',
                    style: TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
                        color: locked ? Brand.muted : Brand.navy)),
                const SizedBox(height: 2),
                Text(
                    step['available_from'] != null
                        ? '$kind · opens ${formatDate(step['available_from'])}'
                        : kind,
                    style: const TextStyle(fontSize: 12, color: Brand.muted)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: locked ? Brand.border : Brand.muted),
          ]),
        ),
      ),
    );
  }
}
