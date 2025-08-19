import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../theme/app_theme.dart';

class AnimatedCounter extends StatefulWidget {
  final double value;
  final String? prefix;
  final String? suffix;
  final TextStyle? style;
  final Duration animationDuration;
  final Curve animationCurve;
  final NumberFormat? numberFormat;
  final int decimalPlaces;
  final bool isMonetary;

  const AnimatedCounter({
    Key? key,
    required this.value,
    this.prefix,
    this.suffix,
    this.style,
    this.animationDuration = AppAnimations.slow,
    this.animationCurve = AppAnimations.defaultCurve,
    this.numberFormat,
    this.decimalPlaces = 2,
    this.isMonetary = false,
  }) : super(key: key);

  @override
  _AnimatedCounterState createState() => _AnimatedCounterState();
}

class _AnimatedCounterState extends State<AnimatedCounter>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _animation;
  late NumberFormat _formatter;

  @override
  void initState() {
    super.initState();
    
    // Initialize formatter
    if (widget.numberFormat != null) {
      _formatter = widget.numberFormat!;
    } else if (widget.isMonetary) {
      _formatter = NumberFormat('#,##0.00');
    } else {
      _formatter = NumberFormat('#,##0.${'0' * widget.decimalPlaces}');
    }

    _animationController = AnimationController(
      duration: widget.animationDuration,
      vsync: this,
    );

    _animation = Tween<double>(
      begin: 0,
      end: widget.value,
    ).animate(CurvedAnimation(
      parent: _animationController,
      curve: widget.animationCurve,
    ));

    _animationController.forward();
  }

  @override
  void didUpdateWidget(AnimatedCounter oldWidget) {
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
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        final formattedValue = _formatter.format(_animation.value);
        final displayText = '${widget.prefix ?? ''}$formattedValue${widget.suffix ?? ''}';
        
        return Text(
          displayText,
          style: widget.style ?? Theme.of(context).textTheme.bodyLarge,
        );
      },
    );
  }
}

class AnimatedMoneyCounter extends StatelessWidget {
  final double amount;
  final TextStyle? style;
  final Duration animationDuration;
  final bool showCurrency;
  final String currency;
  final String? prefix;

  const AnimatedMoneyCounter({
    Key? key,
    required this.amount,
    this.style,
    this.animationDuration = AppAnimations.slow,
    this.showCurrency = true,
    this.currency = 'KSh',
    this.prefix,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    String? finalPrefix;
    if (prefix != null) {
      finalPrefix = prefix;
    } else if (showCurrency) {
      finalPrefix = '$currency ';
    }

    return AnimatedCounter(
      value: amount,
      prefix: finalPrefix,
      style: style,
      animationDuration: animationDuration,
      isMonetary: true,
    );
  }
}

class AnimatedPercentageCounter extends StatelessWidget {
  final double percentage;
  final TextStyle? style;
  final Duration animationDuration;

  const AnimatedPercentageCounter({
    Key? key,
    required this.percentage,
    this.style,
    this.animationDuration = AppAnimations.slow,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AnimatedCounter(
      value: percentage,
      suffix: '%',
      style: style,
      animationDuration: animationDuration,
      decimalPlaces: 1,
    );
  }
}

class AnimatedIntCounter extends StatelessWidget {
  final int count;
  final TextStyle? style;
  final Duration animationDuration;
  final String? suffix;

  const AnimatedIntCounter({
    Key? key,
    required this.count,
    this.style,
    this.animationDuration = AppAnimations.slow,
    this.suffix,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AnimatedCounter(
      value: count.toDouble(),
      suffix: suffix,
      style: style,
      animationDuration: animationDuration,
      decimalPlaces: 0,
      numberFormat: NumberFormat('#,##0'),
    );
  }
}