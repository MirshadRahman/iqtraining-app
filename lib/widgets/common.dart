import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "14 Nov 2026" from a Unix timestamp in seconds.
String formatDate(dynamic seconds) {
  if (seconds is! num || seconds <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(seconds.toInt() * 1000);
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// "Today", "2 days ago", "3 weeks ago".
String timeAgo(dynamic seconds) {
  if (seconds is! num || seconds <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(seconds.toInt() * 1000);
  final days = DateTime.now().difference(d).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  if (days < 7) return '$days days ago';
  if (days < 14) return '1 week ago';
  if (days < 60) return '${days ~/ 7} weeks ago';
  return formatDate(seconds);
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding, this.onTap});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Padding(
      padding: padding ?? const EdgeInsets.all(16),
      child: child,
    );
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Color(0x0F182449), blurRadius: 2, offset: Offset(0, 1)),
          BoxShadow(color: Color(0x12182449), blurRadius: 18, offset: Offset(0, 6)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? body : InkWell(onTap: onTap, child: body),
      ),
    );
  }
}

class ProgressLine extends StatelessWidget {
  const ProgressLine(this.percent, {super.key, this.light = false});
  final int percent;
  final bool light;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: LinearProgressIndicator(
        value: (percent.clamp(0, 100)) / 100,
        minHeight: 6,
        backgroundColor: light ? Colors.white30 : Brand.line,
        valueColor: AlwaysStoppedAnimation(light ? Colors.white : Brand.teal),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text,
      {super.key, this.icon, this.color = Brand.teal, this.bg = Brand.mintSoft});
  final String text;
  final IconData? icon;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
        ],
        Text(text,
            style: TextStyle(
                color: color, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 6),
        child: Text(text.toUpperCase(),
            style: const TextStyle(
                fontSize: 13,
                letterSpacing: .8,
                color: Brand.muted,
                fontWeight: FontWeight.w700)),
      );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label,
      {super.key, required this.onPressed, this.icon, this.busy = false, this.color = Brand.teal});
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: color,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        onPressed: busy ? null : onPressed,
        child: busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
              ]),
      ),
    );
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator(color: Brand.teal));
}

class MessageView extends StatelessWidget {
  const MessageView(
      {super.key, required this.icon, required this.title, this.text, this.action, this.onAction});
  final IconData icon;
  final String title;
  final String? text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 52, color: Brand.grey),
          const SizedBox(height: 14),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
          if (text != null) ...[
            const SizedBox(height: 8),
            Text(text!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Brand.muted, fontSize: 15, height: 1.4)),
          ],
          if (action != null) ...[
            const SizedBox(height: 20),
            SizedBox(
                width: 200,
                child: PrimaryButton(action!, onPressed: onAction)),
          ],
        ]),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView(this.message, {super.key, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => MessageView(
        icon: Icons.wifi_off_rounded,
        title: 'Couldn\'t load this',
        text: message,
        action: 'Try again',
        onAction: onRetry,
      );
}

/// Course thumbnail with a coloured fallback.
class CourseThumb extends StatelessWidget {
  const CourseThumb(this.url, {super.key, this.size = 56});
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      color: Brand.navy,
      child: Icon(Icons.menu_book_rounded, color: Colors.white, size: size * .45),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: url == null
          ? fallback
          : Image.network(url!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => fallback),
    );
  }
}

/// One course in a list.
class CourseTile extends StatelessWidget {
  const CourseTile(this.course, {super.key, required this.onTap});
  final Map<String, dynamic> course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final status = course['status'] as String? ?? 'not_started';
    final pct = (course['percentage'] as num?)?.toInt() ?? 0;
    final (Color dot, String meta) = switch (status) {
      'completed' => (Brand.green, 'Completed ${formatDate(course['completed_at'])}'.trim()),
      'in_progress' => (
          Brand.teal,
          [
            'In progress',
            if (timeAgo(course['last_active']).isNotEmpty) timeAgo(course['last_active']),
          ].join(' · ')
        ),
      _ => (Brand.grey, 'Not started'),
    };
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(children: [
        CourseThumb(course['image'] as String?, size: 56),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(meta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Brand.muted)),
              ),
            ]),
            const SizedBox(height: 4),
            Text(course['title'] as String? ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.25)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: ProgressLine(pct)),
              const SizedBox(width: 8),
              Text('$pct%',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            ]),
          ]),
        ),
        const SizedBox(width: 8),
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(color: Brand.mintSoft, shape: BoxShape.circle),
          child: const Icon(Icons.chevron_right_rounded, color: Brand.teal),
        ),
      ]),
    );
  }
}

/// Keeps scrolling content from showing through the phone's status bar:
/// a solid strip the height of the status bar, with light or dark icons.
class StatusBarScrim extends StatelessWidget {
  const StatusBarScrim({super.key, required this.child, this.color = Brand.navy});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final dark = color.computeLuminance() < .5;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Stack(children: [
        Positioned.fill(child: child),
        Positioned(top: 0, left: 0, right: 0, height: top, child: ColoredBox(color: color)),
      ]),
    );
  }
}

/// Space to leave at the bottom of a scrolling screen so its last button
/// clears the phone's navigation bar (3-button or gesture), plus a margin.
double bottomGap(BuildContext context, [double extra = 32]) {
  final mq = MediaQuery.of(context);
  final nav = [mq.viewPadding.bottom, mq.padding.bottom, mq.systemGestureInsets.bottom]
      .reduce((a, b) => a > b ? a : b);
  // Some Android builds report 0 while still drawing the bar over the app.
  return (nav < 24 ? 48 : nav) + extra;
}
