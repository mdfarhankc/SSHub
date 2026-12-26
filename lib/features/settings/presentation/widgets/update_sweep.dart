import 'package:material_ui/material_ui.dart';

// Tints the first [fill] of its width and sweeps a light band across it.
class UpdateSweep extends StatefulWidget {
  final double fill;
  final double bandWidth;
  final Duration period;
  final bool animate;
  final bool showFill;

  const UpdateSweep.checking({super.key, required this.animate})
    : fill = 1,
      bandWidth = 310,
      period = const Duration(milliseconds: 1200),
      showFill = false;

  const UpdateSweep.downloading({
    super.key,
    required double progress,
    required this.animate,
  }) : fill = progress,
       bandWidth = 130,
       period = const Duration(milliseconds: 1000),
       showFill = true;

  @override
  State<UpdateSweep> createState() => _UpdateSweepState();
}

class _UpdateSweepState extends State<UpdateSweep>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: widget.period,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _controller.repeat();
  }

  @override
  void didUpdateWidget(UpdateSweep oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate == oldWidget.animate) return;
    widget.animate ? _controller.repeat() : _controller.stop();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _SweepPainter(
        animation: _controller,
        color: Theme.of(context).colorScheme.primary,
        fill: widget.fill,
        bandWidth: widget.bandWidth,
        showFill: widget.showFill,
        showBand: widget.animate,
      ),
    ),
  );
}

class _SweepPainter extends CustomPainter {
  static const _sweepShare = 0.8;

  final Animation<double> animation;
  final Color color;
  final double fill;
  final double bandWidth;
  final bool showFill;
  final bool showBand;

  _SweepPainter({
    required this.animation,
    required this.color,
    required this.fill,
    required this.bandWidth,
    required this.showFill,
    required this.showBand,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & Size(size.width * fill, size.height);
    if (area.isEmpty) return;
    if (showFill) {
      canvas.drawRect(area, Paint()..color = color.withValues(alpha: 0.18));
    }
    if (!showBand) return;

    final share = showFill ? 1.0 : _sweepShare;
    final t = Curves.easeInOutSine.transform(
      (animation.value / share).clamp(0.0, 1.0),
    );
    final left = -bandWidth + (area.width + bandWidth) * t;
    final band = Rect.fromLTWH(left, 0, bandWidth, size.height);
    final edge = color.withValues(alpha: 0);
    canvas
      ..save()
      ..clipRect(area)
      ..drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            colors: [edge, color.withValues(alpha: 0.24), edge],
          ).createShader(band),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_SweepPainter old) =>
      old.fill != fill ||
      old.color != color ||
      old.bandWidth != bandWidth ||
      old.showFill != showFill ||
      old.showBand != showBand;
}
