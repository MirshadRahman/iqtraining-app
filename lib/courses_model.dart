import 'package:flutter/foundation.dart';

import 'api.dart';

/// The learner's enrolled courses, shared by the Home and Courses tabs.
class CoursesModel extends ChangeNotifier {
  CoursesModel._();
  static final CoursesModel instance = CoursesModel._();

  List<Json> courses = [];
  int? resumeCourseId;
  Map<String, int> counts = const {};
  bool loading = false;
  String? error;
  bool loadedOnce = false;

  Json? get resumeCourse {
    if (resumeCourseId == null) return null;
    for (final c in courses) {
      if (c['id'] == resumeCourseId) return c;
    }
    return null;
  }

  Future<void> load() async {
    if (loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final data = await Api.instance.courses();
      courses = (data['courses'] as List? ?? [])
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      resumeCourseId = (data['resume_course_id'] as num?)?.toInt();
      counts = Map<String, dynamic>.from(data['counts'] as Map? ?? {})
          .map((k, v) => MapEntry(k, (v as num).toInt()));
      loadedOnce = true;
    } on ApiException catch (e) {
      error = e.message;
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  void clear() {
    courses = [];
    resumeCourseId = null;
    counts = const {};
    loadedOnce = false;
    error = null;
  }
}
