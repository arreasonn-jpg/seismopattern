import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../theme/index.dart';

/// Ekran boyutu breakpoint'leri
class Breakpoints {
  static const double mobile = 600;
  static const double tablet = 900;
  static const double desktop = 1200;
  static const double largeDesktop = 1600;

  static bool isMobile(BuildContext context) =>
      MediaQuery.of(context).size.width < mobile;

  static bool isTablet(BuildContext context) =>
      MediaQuery.of(context).size.width >= mobile &&
      MediaQuery.of(context).size.width < desktop;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= desktop;

  static bool isLargeDesktop(BuildContext context) =>
      MediaQuery.of(context).size.width >= largeDesktop;
}

/// Responsive grid delegate
class ResponsiveGridDelegate extends SliverGridDelegate {
  final double minItemWidth;
  final double maxItemWidth;
  final double childAspectRatio;
  final double crossAxisSpacing;
  final double mainAxisSpacing;

  const ResponsiveGridDelegate({
    required this.minItemWidth,
    required this.maxItemWidth,
    this.childAspectRatio = 1.0,
    this.crossAxisSpacing = AppTheme.spaceMD,
    this.mainAxisSpacing = AppTheme.spaceMD,
  });

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final crossAxisExtent = constraints.crossAxisExtent;
    // Hem min hem max genisligi birlikte ele al.
    final minCount =
        ((crossAxisExtent + crossAxisSpacing) /
                (maxItemWidth + crossAxisSpacing))
            .ceil()
            .clamp(1, 10);
    final maxCount =
        ((crossAxisExtent + crossAxisSpacing) /
                (minItemWidth + crossAxisSpacing))
            .floor()
            .clamp(1, 10);
    final itemCount = (minCount <= maxCount) ? minCount : maxCount;
    final itemWidth = (crossAxisExtent - (itemCount - 1) * crossAxisSpacing) / itemCount;
    final childHeight = itemWidth / childAspectRatio;

    return SliverGridRegularTileLayout(
      crossAxisCount: itemCount,
      mainAxisStride: childHeight + mainAxisSpacing,
      crossAxisStride: itemWidth + crossAxisSpacing,
      childMainAxisExtent: childHeight,
      childCrossAxisExtent: itemWidth,
      reverseCrossAxis: axisDirectionIsReversed(constraints.crossAxisDirection),
    );
  }

  @override
  bool shouldRelayout(covariant SliverGridDelegate oldDelegate) {
    return oldDelegate is! ResponsiveGridDelegate ||
        oldDelegate.minItemWidth != minItemWidth ||
        oldDelegate.maxItemWidth != maxItemWidth ||
        oldDelegate.childAspectRatio != childAspectRatio ||
        oldDelegate.crossAxisSpacing != crossAxisSpacing ||
        oldDelegate.mainAxisSpacing != mainAxisSpacing;
  }
}

/// Responsive builder widget
class ResponsiveBuilder extends StatelessWidget {
  final Widget Function(BuildContext, BoxConstraints) builder;
  final Widget? mobile;
  final Widget? tablet;
  final Widget? desktop;

  const ResponsiveBuilder({
    super.key,
    required this.builder,
    this.mobile,
    this.tablet,
    this.desktop,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < Breakpoints.mobile && mobile != null) {
          return mobile!;
        } else if (constraints.maxWidth < Breakpoints.desktop && tablet != null) {
          return tablet!;
        } else if (desktop != null) {
          return desktop!;
        }
        return builder(context, constraints);
      },
    );
  }
}

/// Responsive value getter
class ResponsiveValue<T> {
  final T mobile;
  final T? tablet;
  final T? desktop;

  const ResponsiveValue({
    required this.mobile,
    this.tablet,
    this.desktop,
  });

  T resolve(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width >= Breakpoints.desktop && desktop != null) {
      return desktop!;
    } else if (width >= Breakpoints.mobile && tablet != null) {
      return tablet!;
    }
    return mobile;
  }
}

/// Extension for easy responsive values
extension ResponsiveValueExtension<T> on ResponsiveValue<T> {
  T get value => resolve(navigatorKey.currentContext!);
}

/// Global navigator key for responsive extensions
final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

/// Responsive padding widget
class ResponsivePadding extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? mobile;
  final EdgeInsetsGeometry? tablet;
  final EdgeInsetsGeometry? desktop;

  const ResponsivePadding({
    super.key,
    required this.child,
    this.mobile,
    this.tablet,
    this.desktop,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    EdgeInsetsGeometry padding;

    if (width >= Breakpoints.desktop && desktop != null) {
      padding = desktop!;
    } else if (width >= Breakpoints.mobile && tablet != null) {
      padding = tablet!;
    } else {
      padding = mobile ?? const EdgeInsets.all(AppTheme.spaceMD);
    }

    return Padding(padding: padding, child: child);
  }
}

/// Responsive column/row switcher
class ResponsiveRowColumn extends StatelessWidget {
  final List<Widget> children;
  final CrossAxisAlignment crossAxisAlignment;
  final MainAxisAlignment mainAxisAlignment;
  final MainAxisSize mainAxisSize;

  const ResponsiveRowColumn({
    super.key,
    required this.children,
    this.crossAxisAlignment = CrossAxisAlignment.start,
    this.mainAxisAlignment = MainAxisAlignment.start,
    this.mainAxisSize = MainAxisSize.max,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Breakpoints.isMobile(context);

    if (isMobile) {
      return Column(
        crossAxisAlignment: crossAxisAlignment,
        mainAxisAlignment: mainAxisAlignment,
        mainAxisSize: mainAxisSize,
        children: children,
      );
    }

    return Row(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisAlignment: mainAxisAlignment,
      mainAxisSize: mainAxisSize,
      children: children,
    );
  }
}

/// Adaptive layout for master-detail pattern
class AdaptiveMasterDetail extends StatelessWidget {
  final Widget master;
  final Widget detail;
  final double masterWidth;
  final bool startWithDetail;

  const AdaptiveMasterDetail({
    super.key,
    required this.master,
    required this.detail,
    this.masterWidth = 320,
    this.startWithDetail = false,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Breakpoints.isMobile(context);
    final isTablet = Breakpoints.isTablet(context);

    if (isMobile) {
      // Mobile: Stack with navigation
      return _MobileMasterDetail(
        master: master,
        detail: detail,
        startWithDetail: startWithDetail,
      );
    }

    if (isTablet) {
      // Tablet: Side by side with smaller master
      return Row(
        children: [
          SizedBox(
            width: masterWidth * 0.8,
            child: master,
          ),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(child: detail),
        ],
      );
    }

    // Desktop: Full side by side
    return Row(
      children: [
        SizedBox(width: masterWidth, child: master),
        const VerticalDivider(width: 1, thickness: 1),
        Expanded(child: detail),
      ],
    );
  }
}

class _MobileMasterDetail extends StatefulWidget {
  final Widget master;
  final Widget detail;
  final bool startWithDetail;

  const _MobileMasterDetail({
    required this.master,
    required this.detail,
    this.startWithDetail = false,
  });

  @override
  State<_MobileMasterDetail> createState() => _MobileMasterDetailState();
}

class _MobileMasterDetailState extends State<_MobileMasterDetail> {
  late bool _showDetail;

  @override
  void initState() {
    super.initState();
    _showDetail = widget.startWithDetail;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Master view (always in background)
        widget.master,

        // Detail view (overlay)
        if (_showDetail)
          Positioned.fill(
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              child: Column(
                children: [
                  // Header with back button
                  Container(
                    padding: const EdgeInsets.all(AppTheme.spaceMD),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: Theme.of(context).colorScheme.outline,
                          width: 1,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back),
                          onPressed: () => setState(() => _showDetail = false),
                          tooltip: 'Geri',
                        ),
                        const SizedBox(width: AppTheme.spaceSM),
                        Expanded(
                          child: Text(
                            'Detay',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Detail content
                  Expanded(child: widget.detail),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Responsive grid view
class ResponsiveGridView extends StatelessWidget {
  final List<Widget> children;
  final double minItemWidth;
  final double maxItemWidth;
  final double childAspectRatio;
  final double spacing;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;
  final bool shrinkWrap;

  const ResponsiveGridView({
    super.key,
    required this.children,
    this.minItemWidth = 280,
    this.maxItemWidth = 400,
    this.childAspectRatio = 1.0,
    this.spacing = AppTheme.spaceMD,
    this.padding,
    this.physics,
    this.shrinkWrap = true,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: padding,
      physics: physics ?? (shrinkWrap ? const NeverScrollableScrollPhysics() : null),
      shrinkWrap: shrinkWrap,
      gridDelegate: ResponsiveGridDelegate(
        minItemWidth: minItemWidth,
        maxItemWidth: maxItemWidth,
        childAspectRatio: childAspectRatio,
        crossAxisSpacing: spacing,
        mainAxisSpacing: spacing,
      ),
      itemCount: children.length,
      itemBuilder: (context, index) => children[index],
    );
  }
}

/// Responsive list/grid switcher
class ResponsiveListGrid extends StatelessWidget {
  final List<Widget> children;
  final double gridMinItemWidth;
  final double gridMaxItemWidth;
  final double gridChildAspectRatio;
  final EdgeInsetsGeometry? padding;
  final ScrollPhysics? physics;
  final bool shrinkWrap;

  const ResponsiveListGrid({
    super.key,
    required this.children,
    this.gridMinItemWidth = 280,
    this.gridMaxItemWidth = 400,
    this.gridChildAspectRatio = 1.0,
    this.padding,
    this.physics,
    this.shrinkWrap = false,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = Breakpoints.isMobile(context);

    if (isMobile) {
      return ListView.separated(
        padding: padding,
        physics: physics,
        shrinkWrap: shrinkWrap,
        itemCount: children.length,
        separatorBuilder: (context, index) => SizedBox(height: AppTheme.spaceSM),
        itemBuilder: (context, index) => children[index],
      );
    }

    return ResponsiveGridView(
      children: children,
      minItemWidth: gridMinItemWidth,
      maxItemWidth: gridMaxItemWidth,
      childAspectRatio: gridChildAspectRatio,
      padding: padding,
      physics: physics,
      shrinkWrap: shrinkWrap,
    );
  }
}