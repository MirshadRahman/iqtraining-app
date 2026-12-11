import 'package:flutter/material.dart';

import '../config.dart';
import '../courses_model.dart';
import '../widgets/common.dart';
import 'course.dart';

class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key});

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  String _filter = 'all';

  static const _filters = [
    ('all', 'All'),
    ('in_progress', 'In progress'),
    ('not_started', 'Not started'),
    ('completed', 'Done'),
  ];

  @override
  Widget build(BuildContext context) {
    final model = CoursesModel.instance;
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final shown = _filter == 'all'
            ? model.courses
            : model.courses.where((c) => c['status'] == _filter).toList();
        return SafeArea(
          bottom: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text('My courses',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  for (final (key, label) in _filters) ...[
                    ChoiceChip(
                      label: Text(key == 'all'
                          ? '$label ${model.courses.length}'
                          : '$label ${model.counts[key] ?? 0}'),
                      selected: _filter == key,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filter = key),
                      selectedColor: Brand.teal,
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _filter == key ? Colors.white : Brand.navy),
                      side: BorderSide(
                          color: _filter == key ? Brand.teal : Brand.border, width: 1.5),
                      shape: const StadiumBorder(),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: RefreshIndicator(
                color: Brand.teal,
                onRefresh: model.load,
                child: _list(model, shown),
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _list(CoursesModel model, List<Map<String, dynamic>> shown) {
    if (!model.loadedOnce) {
      return model.error != null
          ? ListView(children: [
              SizedBox(height: 400, child: ErrorView(model.error!, onRetry: model.load))
            ])
          : const LoadingView();
    }
    if (shown.isEmpty) {
      return ListView(children: const [
        SizedBox(
          height: 360,
          child: MessageView(
            icon: Icons.menu_book_outlined,
            title: 'Nothing here',
            text: 'Courses you buy on iqtraining.co.uk appear in this list.',
          ),
        ),
      ]);
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      itemCount: shown.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) =>
          CourseTile(shown[i], onTap: () => CourseScreen.open(context, shown[i])),
    );
  }
}
