import 'package:flutter/material.dart';

import '../config.dart';
import '../courses_model.dart';
import '../session.dart';
import '../widgets/common.dart';
import 'course.dart';
import 'login.dart' show Logo;
import 'shell.dart';
import 'step.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final model = CoursesModel.instance;
    final name = Session.instance.firstName;
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final top = MediaQuery.of(context).padding.top;
        return RefreshIndicator(
          color: Brand.teal,
          onRefresh: model.load,
          child: ListView(padding: EdgeInsets.zero, children: [
            Container(
              color: Brand.navy,
              padding: EdgeInsets.fromLTRB(20, top + 20, 20, 70),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Logo(size: 22),
                const SizedBox(height: 18),
                Text(_greeting(),
                    style: const TextStyle(
                        color: Brand.mint, fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(name.isEmpty ? 'Welcome back' : 'Hi $name',
                    style: const TextStyle(
                        color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700)),
              ]),
            ),
            Transform.translate(
              offset: const Offset(0, -50),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: _body(context, model),
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _body(BuildContext context, CoursesModel model) {
    if (!model.loadedOnce) {
      if (model.error != null) {
        return AppCard(
            child: SizedBox(
                height: 320, child: ErrorView(model.error!, onRetry: model.load)));
      }
      return const AppCard(child: SizedBox(height: 200, child: LoadingView()));
    }

    final resume = model.resumeCourse;
    final firstToStart = model.courses
        .where((c) => c['status'] == 'not_started')
        .cast<Map<String, dynamic>?>()
        .firstWhere((_) => true, orElse: () => null);
    final list = model.courses.where((c) => c['id'] != resume?['id']).take(3).toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (resume != null)
        _ResumeCard(course: resume)
      else if (firstToStart != null)
        _ResumeCard(course: firstToStart, start: true)
      else
        AppCard(
          child: MessageView(
            icon: Icons.menu_book_outlined,
            title: model.courses.isEmpty ? 'No courses yet' : 'All caught up',
            text: model.courses.isEmpty
                ? 'Courses you buy on iqtraining.co.uk appear here.'
                : 'You\'ve finished every course. Your certificates are ready.',
          ),
        ),
      const SizedBox(height: 16),
      Row(children: [
        _Stat('${model.counts['in_progress'] ?? 0}', 'In progress'),
        const SizedBox(width: 10),
        _Stat('${model.counts['not_started'] ?? 0}', 'Not started'),
        const SizedBox(width: 10),
        _Stat('${model.counts['completed'] ?? 0}', 'Completed'),
      ]),
      if (list.isNotEmpty) ...[
        const SizedBox(height: 20),
        Row(children: [
          const Expanded(
            child: Text('My courses',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          TextButton(
            onPressed: () => ShellScope.of(context).goTo(Shell.courses),
            child: const Text('See all',
                style: TextStyle(color: Brand.teal, fontWeight: FontWeight.w700)),
          ),
        ]),
        for (final c in list) ...[
          CourseTile(c, onTap: () => CourseScreen.open(context, c)),
          const SizedBox(height: 12),
        ],
      ],
    ]);
  }
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard({required this.course, this.start = false});
  final Map<String, dynamic> course;
  final bool start;

  @override
  Widget build(BuildContext context) {
    final pct = (course['percentage'] as num?)?.toInt() ?? 0;
    final stepId = (course['resume_step_id'] as num?)?.toInt();
    final next = course['resume_title'] as String?;
    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Pill(start ? 'Ready when you are' : 'Pick up where you left off',
            icon: Icons.schedule_rounded),
        const SizedBox(height: 12),
        Text(course['title'] as String? ?? '',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.2)),
        if (next != null) ...[
          const SizedBox(height: 4),
          Text('Next: $next',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Brand.muted, fontSize: 14, height: 1.35)),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: ProgressLine(pct)),
          const SizedBox(width: 10),
          Text('$pct%', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 14),
        PrimaryButton(
          start ? 'Start course' : 'Resume lesson',
          icon: Icons.play_arrow_rounded,
          onPressed: () {
            final id = (course['id'] as num).toInt();
            if (stepId != null && course['resume_type'] != 'quiz') {
              StepScreen.open(context, courseId: id, stepId: stepId);
            } else {
              CourseScreen.open(context, course);
            }
          },
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
        child: AppCard(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(children: [
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: Brand.muted)),
          ]),
        ),
      );
}
