// The section link badge (AR-001). This file held the phone's SONG section
// bar (chips with an inline rename, a repeat stepper and a delete x, and the
// "Play song" button); ui-020 C replaced it with the phone arrange view's
// section row (phone_section_row.dart) and the top bar's play button.
import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// AR-001: link icon + group number, tinted per group.
class LinkBadge extends StatelessWidget {
  const LinkBadge({super.key, required this.group});
  final int group;

  static const _colors = [LT.blue, LT.amber, LT.pink, LT.lime];

  @override
  Widget build(BuildContext context) {
    final color = _colors[(group - 1) % _colors.length];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.link, size: 12, color: color),
        Text(
          '$group',
          style: LTType.mono(size: 10, weight: FontWeight.w700, color: color),
        ),
      ],
    );
  }
}
