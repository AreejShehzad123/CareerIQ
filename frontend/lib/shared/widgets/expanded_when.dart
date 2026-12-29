import 'package:flutter/widgets.dart';

/// A panel in a [Flex] that is a row on wide screens and a column on narrow
/// ones. In a scrolling column there is no height to share, so [Expanded] is
/// only used for the row; the column gives the panel its full width instead.
class ExpandedWhen extends StatelessWidget {
  const ExpandedWhen({super.key, required this.wide, this.flex = 1, required this.child});

  final bool wide;
  final int flex;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      wide ? Expanded(flex: flex, child: child) : SizedBox(width: double.infinity, child: child);
}
