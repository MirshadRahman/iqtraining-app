import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Sleek rounded line icons (24x24, round caps and joins).
class LineIcons {
  static const home = '<path d="M3.5 10.5 12 4l8.5 6.5"/><path d="M5.5 9.2V19a1 1 0 0 0 1 1H10v-5.5h4V20h3.5a1 1 0 0 0 1-1V9.2"/>';
  static const book = '<path d="M12 6.5C10.3 5.2 7.9 4.5 4.5 4.5v13c3.4 0 5.8.7 7.5 2 1.7-1.3 4.1-2 7.5-2v-13c-3.4 0-5.8.7-7.5 2Z"/><path d="M12 6.5v13"/>';
  static const award = '<circle cx="12" cy="9" r="5.5"/><path d="M8.6 13.4 7.5 20.5 12 18l4.5 2.5-1.1-7.1"/>';
  static const chat = '<path d="M20 11.5c0 3.9-3.6 7-8 7-1.1 0-2.2-.2-3.1-.6L4.5 19.5l1.2-3.6C4.6 14.7 4 13.2 4 11.5c0-3.9 3.6-7 8-7s8 3.1 8 7Z"/>';
  static const user = '<circle cx="12" cy="8.5" r="3.8"/><path d="M4.8 19.8c1.4-3.3 4-5 7.2-5s5.8 1.7 7.2 5"/>';
}

class LineIcon extends StatelessWidget {
  const LineIcon(this.paths, {super.key, this.size = 24, this.color, this.stroke = 1.6});
  final String paths;
  final double size;
  final Color? color;
  final double stroke;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? Colors.black;
    return SvgPicture.string(
      '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" '
      'stroke="#000" stroke-width="$stroke" stroke-linecap="round" '
      'stroke-linejoin="round">$paths</svg>',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
    );
  }
}
