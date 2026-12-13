import 'package:flutter/widgets.dart';

/// Material window size classes, by available width in logical pixels.
///
/// compact: phones (portrait), Flip cover and inner screens, iPad Slide Over.
/// medium: unfolded foldables, small tablets, iPad mini portrait.
/// expanded: tablets and iPads in landscape, phones in landscape.
enum WindowSize { compact, medium, expanded }

WindowSize windowSizeFor(double width) => width < 600
    ? WindowSize.compact
    : width < 840
        ? WindowSize.medium
        : WindowSize.expanded;

extension ResponsiveContext on BuildContext {
  WindowSize get windowSize => windowSizeFor(MediaQuery.sizeOf(this).width);

  /// A phone held sideways: little height, so heroes and bars must shrink.
  bool get isShortLandscape {
    final size = MediaQuery.sizeOf(this);
    return size.height < 500 && size.width > size.height;
  }
}

/// Centers [child] and caps its width so text and forms stay readable on
/// tablets. Below [maxWidth] the padding is zero, so phone layouts are
/// unchanged; above it, symmetric padding keeps the constraints tight.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, this.maxWidth = 720, required this.child});

  final double maxWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          // Always a Padding (zero below the cap) so crossing the cap on
          // rotation or unfold never remounts the child and its state.
          final extra = constraints.hasBoundedWidth
              ? (constraints.maxWidth - maxWidth).clamp(0.0, double.infinity)
              : 0.0;
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: extra / 2),
            child: child,
          );
        },
      );
}
