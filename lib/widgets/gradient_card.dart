import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class GradientCard extends StatelessWidget {
  final Widget child;
  final List<Color> gradientColors;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final double borderRadius;
  final double? elevation;
  final AlignmentGeometry beginAlignment;
  final AlignmentGeometry endAlignment;

  const GradientCard({
    Key? key,
    required this.child,
    required this.gradientColors,
    this.margin,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.onTap,
    this.borderRadius = AppTheme.borderRadius,
    this.elevation,
    this.beginAlignment = Alignment.topLeft,
    this.endAlignment = Alignment.bottomRight,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    Widget card = Container(
      margin: margin ?? EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradientColors,
          begin: beginAlignment,
          end: endAlignment,
        ),
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: elevation ?? AppTheme.cardElevation,
            spreadRadius: 1,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Container(
        padding: padding,
        child: child,
      ),
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(borderRadius),
          child: card,
        ),
      );
    }

    return card;
  }
}

// Pre-defined gradient cards for common use cases
class MPesaGradientCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  const MPesaGradientCard({
    Key? key,
    required this.child,
    this.margin,
    this.padding,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GradientCard(
      gradientColors: [
        AppTheme.mpesaGreen,
        AppTheme.mpesaDarkGreen,
      ],
      margin: margin,
      padding: padding,
      onTap: onTap,
      child: child,
    );
  }
}

class AccentGradientCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? margin;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;

  const AccentGradientCard({
    Key? key,
    required this.child,
    this.margin,
    this.padding,
    this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return GradientCard(
      gradientColors: [
        AppTheme.mpesaAccent,
        AppTheme.mpesaAccent.withOpacity(0.8),
      ],
      margin: margin,
      padding: padding,
      onTap: onTap,
      child: child,
    );
  }
}