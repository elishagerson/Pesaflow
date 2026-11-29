import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pesaflow/core/theme/app_theme.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/presentation/state/insight_provider.dart';
import 'package:pesaflow/presentation/common/widgets/tactile_spring_container.dart';
import 'package:pesaflow/core/utils/haptics.dart';
import 'package:pesaflow/core/utils/pesaflow_icons.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';

class MorphingInsightCard extends StatefulWidget {
  final InsightData data;
  final int index;
  final bool? expanded;
  final VoidCallback? onTap;
  final double? width;
  final EdgeInsetsGeometry? margin;
  final bool compactGrid;

  const MorphingInsightCard({
    super.key,
    required this.data,
    this.index = 0,
    this.expanded,
    this.onTap,
    this.width,
    this.margin,
    this.compactGrid = false,
  });

  @override
  State<MorphingInsightCard> createState() => _MorphingInsightCardState();
}

class _MorphingInsightCardState extends State<MorphingInsightCard>
    with TickerProviderStateMixin {
  bool _expanded = false;
  late AnimationController _expandController;
  late Animation<double> _expandAnimation;
  late AnimationController _counterController;

  @override
  void initState() {
    super.initState();
    _expanded = widget.expanded ?? false;
    _expandController = AnimationController(
      vsync: this,
      duration: MotionTokens.durationEntrance,
    );
    _expandAnimation = CurvedAnimation(
      parent: _expandController,
      curve: MotionTokens.curveEntrance,
      reverseCurve: MotionTokens.curveExit,
    );
    if (_expanded) {
      _expandController.value = 1.0;
    }

    _counterController = AnimationController(
      vsync: this,
      duration: MotionTokens.durationSheet,
    );
  }

  bool _counterStarted = false;
  Timer? _counterTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_counterStarted) {
      _counterStarted = true;
      if (context.isReducedMotion || widget.index == 0) {
        if (context.isReducedMotion) {
          _counterController.value = 1.0;
        } else {
          _counterController.forward();
        }
      } else {
        _counterTimer = Timer(Duration(milliseconds: widget.index * 80), () {
          if (mounted) _counterController.forward();
        });
      }
    }
  }

  void _animateExpand(bool expand) {
    if (context.isReducedMotion) {
      _expandController.value = expand ? 1.0 : 0.0;
      return;
    }
    if (expand) {
      _expandController.forward();
    } else {
      _expandController.reverse();
    }
  }

  @override
  void didUpdateWidget(covariant MorphingInsightCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded != null && widget.expanded != oldWidget.expanded) {
      _expanded = widget.expanded!;
      _animateExpand(_expanded);
    }
  }

  @override
  void dispose() {
    _counterTimer?.cancel();
    _expandController.dispose();
    _counterController.dispose();
    super.dispose();
  }

  Severity _computeSeverity() {
    final s = '${widget.data.title} ${widget.data.subtitle}'.toLowerCase();
    if (s.contains('higher') ||
        s.contains('up ') ||
        s.contains('increased') ||
        s.contains('over')) {
      return Severity.warning;
    }
    if (s.contains('lower') ||
        s.contains('down ') ||
        s.contains('decreased') ||
        s.contains('saved')) {
      return Severity.good;
    }
    return Severity.neutral;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = widget.data.color;
    final severity = _computeSeverity();

    return TactileSpringContainer(
      onTap: () {
        PesaHaptics.light();
        if (widget.onTap != null) {
          widget.onTap!();
        } else {
          setState(() => _expanded = !_expanded);
          _animateExpand(_expanded);
        }
      },
      child: AnimatedBuilder(
        animation: _expandAnimation,
        builder: (context, _) {
          final glowOpacity = 0.08 + _expandAnimation.value * 0.12;

          return Container(
            width: widget.width ?? (widget.compactGrid ? double.infinity : 280),
            margin:
                widget.margin ??
                (widget.compactGrid
                    ? EdgeInsets.zero
                    : const EdgeInsets.only(right: kSpacing12)),
            decoration: BoxDecoration(
              color: context.appColors.surfaceHigh,
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              border: Border.all(
                color: color.withValues(
                  alpha: 0.2 + _expandAnimation.value * 0.2,
                ),
                width: 0.5 + _expandAnimation.value * 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: glowOpacity),
                  blurRadius: 12 + _expandAnimation.value * 16,
                  spreadRadius: _expandAnimation.value * 2,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              child: Stack(
                children: [
                  // Severity gradient bar at top
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      height: 3 + _expandAnimation.value * 2,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: _severityGradient(severity),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.all(
                      widget.compactGrid ? kSpacing14 : kSpacing16,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.compactGrid) ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(kSpacing6),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusSmall,
                                  ),
                                ),
                                child: PulseIcon(
                                  icon: widget.data.icon,
                                  color: color,
                                  size: 18,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kSpacing6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _severityColor(severity)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusSmall,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _severityIcon(severity),
                                      size: 10,
                                      color: _severityColor(severity),
                                    ),
                                    const SizedBox(width: kSpacing4),
                                    Text(
                                      _severityLabel(severity),
                                      style: context.ts(
                                        9,
                                        fontWeight: FontWeight.w700,
                                        color: _severityColor(severity),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: kSpacing10),
                          Text(
                            widget.data.title,
                            style: context.ts(14, fontWeight: FontWeight.w700),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: kSpacing4),
                        ] else ...[
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(kSpacing6),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusSmall,
                                  ),
                                ),
                                child: PulseIcon(
                                  icon: widget.data.icon,
                                  color: color,
                                  size: 18,
                                ),
                              ),
                              const SizedBox(width: kSpacing8),
                              Expanded(
                                child: Text(
                                  widget.data.title,
                                  style: context.ts(
                                    14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              // Severity badge
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kSpacing6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: _severityColor(severity)
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(
                                    AppTheme.radiusSmall,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _severityIcon(severity),
                                      size: 10,
                                      color: _severityColor(severity),
                                    ),
                                    const SizedBox(width: kSpacing4),
                                    Text(
                                      _severityLabel(severity),
                                      style: context.ts(
                                        9,
                                        fontWeight: FontWeight.w700,
                                        color: _severityColor(severity),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: kSpacing8),
                        ],
                        AnimatedSize(
                          duration: context.motionDuration(
                            MotionTokens.durationNormal,
                          ),
                          curve: MotionTokens.curveStandard,
                          alignment: Alignment.topCenter,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.data.subtitle,
                                style: context.ts(
                                  widget.compactGrid ? 12 : 13,
                                  color: theme.colorScheme.onSurface.withValues(
                                    alpha: 0.7,
                                  ),
                                ),
                                maxLines: _expanded ? 5 : 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<Color> _severityGradient(Severity s) {
    switch (s) {
      case Severity.good:
        return [context.appColors.incomeColor, AppTheme.incomeColorDark];
      case Severity.warning:
        return [context.appColors.expenseColor, AppTheme.expenseColorDark];
      case Severity.neutral:
        return [AppTheme.transferColor, AppTheme.transferColorDark];
    }
  }

  Color _severityColor(Severity s) {
    switch (s) {
      case Severity.good:
        return context.appColors.incomeColor;
      case Severity.warning:
        return context.appColors.expenseColor;
      case Severity.neutral:
        return AppTheme.transferColor;
    }
  }

  IconData _severityIcon(Severity s) {
    switch (s) {
      case Severity.good:
        return PesaFlowIcons.arrowDown;
      case Severity.warning:
        return PesaFlowIcons.arrowUp;
      case Severity.neutral:
        return PesaFlowIcons.remove;
    }
  }

  String _severityLabel(Severity s) {
    switch (s) {
      case Severity.good:
        return 'GOOD';
      case Severity.warning:
        return 'UP';
      case Severity.neutral:
        return 'FLAT';
    }
  }
}

enum Severity { good, warning, neutral }

class PulseIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;

  const PulseIcon({
    super.key,
    required this.icon,
    required this.color,
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    return Icon(icon, size: size, color: color);
  }
}
