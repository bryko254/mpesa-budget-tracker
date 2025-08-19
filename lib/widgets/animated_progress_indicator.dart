import 'package:flutter/material.dart';
import 'dart:math' as math;
import '../theme/app_theme.dart';

class AnimatedLinearProgressIndicator extends StatefulWidget {
  final double value;
  final Color? progressColor;
  final Color? backgroundColor;
  final double height;
  final Duration animationDuration;
  final Curve animationCurve;
  final Widget? label;
  final bool showPercentage;

  const AnimatedLinearProgressIndicator({
    Key? key,
    required this.value,
    this.progressColor,
    this.backgroundColor,
    this.height = 8.0,
    this.animationDuration = AppAnimations.slow,
    this.animationCurve = AppAnimations.defaultCurve,
    this.label,
    this.showPercentage = false,
  }) : super(key: key);

  @override
  _AnimatedLinearProgressIndicatorState createState() =>
      _AnimatedLinearProgressIndicatorState();
}

class _AnimatedLinearProgressIndicatorState
    extends State<AnimatedLinearProgressIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: widget.animationDuration,
      vsync: this,
    );
    _animation = Tween<double>(
      begin: 0.0,
      end: widget.value,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: widget.animationCurve,
    ));

    _animationController.forward();
  }

  @override
  void didUpdateWidget(AnimatedLinearProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _animation = Tween<double>(
        begin: _animation.value,
        end: widget.value,
      ).animate(CurvedAnimation(
        parent: _animationController,
        curve: widget.animationCurve,
      ));
      _animationController
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          widget.label!,
          SizedBox(height: AppSpacing.sm),
        ],
        Stack(
          children: [
            Container(
              height: widget.height,
              decoration: BoxDecoration(
                color: widget.backgroundColor ??
                    Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(widget.height / 2),
              ),
            ),
            AnimatedBuilder(
              animation: _animation,
              builder: (context, child) {
                return Container(
                  height: widget.height,
                  width: MediaQuery.of(context).size.width * _animation.value,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        widget.progressColor ?? AppTheme.mpesaGreen,
                        (widget.progressColor ?? AppTheme.mpesaGreen).withOpacity(0.8),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(widget.height / 2),
                    boxShadow: [
                      BoxShadow(
                        color: (widget.progressColor ?? AppTheme.mpesaGreen).withOpacity(0.3),
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        if (widget.showPercentage) ...[
          SizedBox(height: AppSpacing.xs),
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return Text(
                '${(_animation.value * 100).toStringAsFixed(1)}%',
                style: Theme.of(context).textTheme.labelSmall,
              );
            },
          ),
        ],
      ],
    );
  }
}

class AnimatedCircularProgressIndicator extends StatefulWidget {
  final double value;
  final Color? progressColor;
  final Color? backgroundColor;
  final double size;
  final double strokeWidth;
  final Duration animationDuration;
  final Curve animationCurve;
  final Widget? child;
  final bool showPercentage;

  const AnimatedCircularProgressIndicator({
    Key? key,
    required this.value,
    this.progressColor,
    this.backgroundColor,
    this.size = 100.0,
    this.strokeWidth = 8.0,
    this.animationDuration = AppAnimations.slow,
    this.animationCurve = AppAnimations.defaultCurve,
    this.child,
    this.showPercentage = false,
  }) : super(key: key);

  @override
  _AnimatedCircularProgressIndicatorState createState() =>
      _AnimatedCircularProgressIndicatorState();
}

class _AnimatedCircularProgressIndicatorState
    extends State<AnimatedCircularProgressIndicator>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: widget.animationDuration,
      vsync: this,
    );
    _animation = Tween<double>(
      begin: 0.0,
      end: widget.value,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: widget.animationCurve,
    ));

    _animationController.forward();
  }

  @override
  void didUpdateWidget(AnimatedCircularProgressIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _animation = Tween<double>(
        begin: _animation.value,
        end: widget.value,
      ).animate(CurvedAnimation(
        parent: _animationController,
        curve: widget.animationCurve,
      ));
      _animationController
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        children: [
          // Background circle
          CustomPaint(
            size: Size(widget.size, widget.size),
            painter: _CircularProgressPainter(
              progress: 1.0,
              color: widget.backgroundColor ?? Colors.grey[300]!,
              strokeWidth: widget.strokeWidth,
            ),
          ),
          // Progress circle
          AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              return CustomPaint(
                size: Size(widget.size, widget.size),
                painter: _CircularProgressPainter(
                  progress: _animation.value,
                  color: widget.progressColor ?? AppTheme.mpesaGreen,
                  strokeWidth: widget.strokeWidth,
                ),
              );
            },
          ),
          // Center content
          if (widget.child != null || widget.showPercentage)
            Center(
              child: widget.child ??
                  (widget.showPercentage
                      ? AnimatedBuilder(
                          animation: _animation,
                          builder: (context, child) {
                            return Text(
                              '${(_animation.value * 100).toInt()}%',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: widget.progressColor ?? AppTheme.mpesaGreen,
                              ),
                            );
                          },
                        )
                      : null),
            ),
        ],
      ),
    );
  }
}

class _CircularProgressPainter extends CustomPainter {
  final double progress;
  final Color color;
  final double strokeWidth;

  _CircularProgressPainter({
    required this.progress,
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (size.width - strokeWidth) / 2;

    const double startAngle = -math.pi / 2;
    final double sweepAngle = 2 * math.pi * progress;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_CircularProgressPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}