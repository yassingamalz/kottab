import 'package:flutter/material.dart';
import 'package:kottab/config/app_colors.dart';
import 'package:kottab/config/art.dart';

/// The emerald ground of the app bars, the main tabs and onboarding: a
/// picture of a star lattice that fades to one side. The app bar paints the
/// top of it and the page below goes on where the bar ends: [offset] is how
/// far down the picture this piece starts.
class HeaderBackground extends StatelessWidget {
  final double offset;
  final bool _endsAtSeam;

  /// Onboarding's header has no fixed height: its two pieces meet here.
  static const double _seam = 440;

  const HeaderBackground({super.key, this.offset = 0}) : _endsAtSeam = false;

  /// The piece that ends where [HeaderBackground.belowSeam] starts.
  const HeaderBackground.aboveSeam({super.key})
      : offset = 0,
        _endsAtSeam = true;

  const HeaderBackground.belowSeam({super.key})
      : offset = _seam,
        _endsAtSeam = false;

  /// Where the page under an app bar starts, status bar included.
  static double belowAppBar(BuildContext context) {
    final view = View.of(context);
    return view.viewPadding.top / view.devicePixelRatio + kToolbarHeight;
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (context, box) {
          final side = box.maxWidth > 520 ? box.maxWidth : 520.0;
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: dark ? AppColors.headerDark : AppColors.header),
            ),
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned(
                  left: 0,
                  top: _endsAtSeam ? null : -offset,
                  bottom: _endsAtSeam ? _seam - side : null,
                  width: side,
                  height: side,
                  child: Image.asset(
                    Art.header,
                    fit: BoxFit.fill,
                    excludeFromSemantics: true,
                    color: dark ? const Color(0xFFA6B0AC) : null,
                    colorBlendMode: BlendMode.modulate,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Puts an emerald band behind the top of a scrolling page, under its first
/// card, and moves it away with the content.
class HeaderScroll extends StatefulWidget {
  final double depth;
  final Widget child;

  const HeaderScroll({super.key, required this.child, this.depth = 72});

  @override
  State<HeaderScroll> createState() => _HeaderScrollState();
}

class _HeaderScrollState extends State<HeaderScroll> {
  final ValueNotifier<double> _pixels = ValueNotifier(0);

  @override
  void dispose() {
    _pixels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (n) {
        if (n.depth == 0 && n.metrics.axis == Axis.vertical) _pixels.value = n.metrics.pixels;
        return false;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: ValueListenableBuilder<double>(
              valueListenable: _pixels,
              builder: (context, pixels, band) => Align(
                alignment: Alignment.topCenter,
                child: Transform.translate(
                  offset: Offset(0, -pixels.clamp(0.0, widget.depth)),
                  child: band,
                ),
              ),
              child: SizedBox(
                height: widget.depth,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
                  child: HeaderBackground(offset: HeaderBackground.belowAppBar(context)),
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}
