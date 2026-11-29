import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pesaflow/core/utils/context_extensions.dart';
import 'package:pesaflow/core/utils/spacing.dart';
import 'package:pesaflow/core/theme/motion_constants.dart';

import 'package:pesaflow/presentation/state/insight_provider.dart';
import 'package:pesaflow/presentation/common/widgets/morphing_insight_card.dart';

class InsightsCarousel extends ConsumerStatefulWidget {
  const InsightsCarousel({super.key});

  @override
  ConsumerState<InsightsCarousel> createState() => _InsightsCarouselState();
}

class _InsightsCarouselState extends ConsumerState<InsightsCarousel> {
  final Set<int> _expandedIndices = {};

  @override
  Widget build(BuildContext context) {
    final insightsAsync = ref.watch(dynamicInsightsProvider);

    return insightsAsync.when(
      data: (insights) {
        if (insights.isEmpty) {
          return const SizedBox.shrink();
        }
        // 2-column grid layout that grows naturally with content (even at
        // large system text scales) and matches heights per row.
        return AnimatedSize(
          duration: context.motionDuration(MotionTokens.durationNormal),
          curve: MotionTokens.curveStandard,
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 114),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (
                  int rowStart = 0;
                  rowStart < insights.length;
                  rowStart += 2
                ) ...[
                  if (rowStart > 0) const SizedBox(height: kSpacing10),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _buildGridCard(
                            context,
                            insights[rowStart],
                            rowStart,
                          ),
                        ),
                        const SizedBox(width: kSpacing10),
                        Expanded(
                          child: rowStart + 1 < insights.length
                              ? _buildGridCard(
                                  context,
                                  insights[rowStart + 1],
                                  rowStart + 1,
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (e, stack) => const SizedBox.shrink(),
    );
  }

  Widget _buildGridCard(BuildContext context, InsightData insight, int index) {
    return MorphingInsightCard(
      data: insight,
      index: index,
      compactGrid: true,
      expanded: _expandedIndices.contains(index),
      onTap: () {
        final route = insight.route;
        if (route != null) {
          context.push(route);
          return;
        }
        setState(() {
          if (_expandedIndices.contains(index)) {
            _expandedIndices.remove(index);
          } else {
            _expandedIndices.add(index);
          }
        });
      },
    );
  }
}
