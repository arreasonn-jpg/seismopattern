import 'package:flutter/material.dart';
import '../theme/index.dart';
import '../widgets/index.dart';

/// Uygulama navigasyon öğeleri
enum AppNavigationItem {
  home(
    'Ana Sayfa',
    Icons.dashboard_outlined,
    Icons.dashboard,
    '/home',
  ),
  zones(
    'Bölgeler',
    Icons.map_outlined,
    Icons.map,
    '/zones',
  ),
  map(
    'Harita',
    Icons.layers_outlined,
    Icons.layers,
    '/map',
  ),
  live(
    'Canlı',
    Icons.waves_outlined,
    Icons.waves,
    '/live',
  ),
  analyze(
    'Analiz',
    Icons.analytics_outlined,
    Icons.analytics,
    '/analyze',
  ),
  compare(
    'Karşılaştır',
    Icons.compare_arrows_outlined,
    Icons.compare_arrows,
    '/compare',
  ),
  settings(
    'Ayarlar',
    Icons.settings_outlined,
    Icons.settings,
    '/settings',
  ),
  about(
    'Hakkında',
    Icons.info_outline,
    Icons.info,
    '/about',
  );

  final String label;
  final IconData iconOutlined;
  final IconData iconFilled;
  final String route;

  const AppNavigationItem(
    this.label,
    this.iconOutlined,
    this.iconFilled,
    this.route,
  );
}

/// Navigasyon durumu
class NavigationState extends ChangeNotifier {
  AppNavigationItem _selectedItem = AppNavigationItem.home;
  bool _isDrawerOpen = false;
  bool _isRailExtended = false;

  AppNavigationItem get selectedItem => _selectedItem;
  bool get isDrawerOpen => _isDrawerOpen;
  bool get isRailExtended => _isRailExtended;

  void selectItem(AppNavigationItem item) {
    if (_selectedItem != item) {
      _selectedItem = item;
      notifyListeners();
    }
  }

  void toggleDrawer() {
    _isDrawerOpen = !_isDrawerOpen;
    notifyListeners();
  }

  void setDrawerOpen(bool open) {
    _isDrawerOpen = open;
    notifyListeners();
  }

  void toggleRailExtended() {
    _isRailExtended = !_isRailExtended;
    notifyListeners();
  }

  void setRailExtended(bool extended) {
    _isRailExtended = extended;
    notifyListeners();
  }
}

/// Responsive navigation scaffold
class ResponsiveNavigationScaffold extends StatefulWidget {
  final Widget child;
  final NavigationState navigationState;
  final PreferredSizeWidget? appBar;
  final Widget? floatingActionButton;
  final FloatingActionButtonLocation? floatingActionButtonLocation;
  final Future<void> Function()? onRefresh;

  const ResponsiveNavigationScaffold({
    super.key,
    required this.child,
    required this.navigationState,
    this.appBar,
    this.floatingActionButton,
    this.floatingActionButtonLocation,
    this.onRefresh,
  });

  @override
  State<ResponsiveNavigationScaffold> createState() => _ResponsiveNavigationScaffoldState();
}

class _ResponsiveNavigationScaffoldState extends State<ResponsiveNavigationScaffold> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Scaffold.drawer'i gercekten acar (navigationState.isDrawerOpen degil).
  void _openDrawer() {
    _scaffoldKey.currentState?.openDrawer();
    widget.navigationState.setDrawerOpen(true);
  }

  Future<void> _handleRefresh() async {
    final cb = widget.onRefresh;
    if (cb == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yenileme islevi kullanilamiyor.')),
      );
      return;
    }
    await cb();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = Breakpoints.isMobile(context);
        final isTablet = Breakpoints.isTablet(context);

        if (isMobile) {
          return _buildMobileScaffold(context);
        } else if (isTablet) {
          return _buildTabletScaffold(context);
        } else {
          return _buildDesktopScaffold(context);
        }
      },
    );
  }

  Widget _buildMobileScaffold(BuildContext context) {
    final theme = Theme.of(context);
    final navState = widget.navigationState;

    return Scaffold(
      key: _scaffoldKey,
      appBar: widget.appBar ??
          AppBar(
            title: Text(navState.selectedItem.label),
            leading: IconButton(
              icon: const Icon(Icons.menu),
              onPressed: _openDrawer,
              tooltip: 'Menü',
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_outlined),
                onPressed: _handleRefresh,
                tooltip: 'Yenile',
              ),
            ],
          ),
      drawer: _buildDrawer(context),
      body: widget.child,
      floatingActionButton: widget.floatingActionButton,
      floatingActionButtonLocation: widget.floatingActionButtonLocation,
    );
  }

  Widget _buildTabletScaffold(BuildContext context) {
    final theme = Theme.of(context);
    final navState = widget.navigationState;

    return Scaffold(
      key: _scaffoldKey,
      appBar: widget.appBar ??
          AppBar(
            title: Text(navState.selectedItem.label),
            leading: IconButton(
              icon: const Icon(Icons.menu),
              onPressed: _openDrawer,
              tooltip: 'Menü',
            ),
            actions: [
              IconButton(
                icon: Icon(navState.isRailExtended ? Icons.chevron_left : Icons.chevron_right),
                onPressed: () => navState.toggleRailExtended(),
                tooltip: navState.isRailExtended ? 'Daralt' : 'Genişlet',
              ),
              IconButton(
                icon: const Icon(Icons.refresh_outlined),
                onPressed: _handleRefresh,
                tooltip: 'Yenile',
              ),
            ],
          ),
      body: Row(
        children: [
          AnimatedContainer(
            duration: AppTheme.durationNormal,
            width: navState.isRailExtended ? 280 : 72,
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: SizedBox(
                  height: constraints.maxHeight,
                  child: NavigationRail(
                    extended: navState.isRailExtended,
                    minWidth: 72,
                    minExtendedWidth: 280,
                    selectedIndex: AppNavigationItem.values.indexOf(navState.selectedItem),
                    onDestinationSelected: (index) {
                      navState.selectItem(AppNavigationItem.values[index]);
                    },
                    labelType: NavigationRailLabelType.none,
                    leading: _buildRailHeader(context),
                    trailing: _buildRailFooter(context),
                    destinations: AppNavigationItem.values.map((item) {
                      return NavigationRailDestination(
                        icon: Icon(item.iconOutlined),
                        selectedIcon: Icon(item.iconFilled),
                        label: Text(item.label),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(child: widget.child),
        ],
      ),
      floatingActionButton: widget.floatingActionButton,
      floatingActionButtonLocation: widget.floatingActionButtonLocation,
    );
  }

  Widget _buildDesktopScaffold(BuildContext context) {
    final theme = Theme.of(context);
    final navState = widget.navigationState;

    return Scaffold(
      appBar: widget.appBar ??
          AppBar(
            title: Text(navState.selectedItem.label),
            leading: IconButton(
              icon: Icon(navState.isRailExtended ? Icons.chevron_left : Icons.chevron_right),
              onPressed: () => navState.toggleRailExtended(),
              tooltip: navState.isRailExtended ? 'Daralt' : 'Genişlet',
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_outlined),
                onPressed: _handleRefresh,
                tooltip: 'Yenile',
              ),
              IconButton(
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => navState.selectItem(AppNavigationItem.settings),
                tooltip: 'Ayarlar',
              ),
              const SizedBox(width: AppTheme.spaceSM),
            ],
          ),
      body: Row(
        children: [
          AnimatedContainer(
            duration: AppTheme.durationNormal,
            width: navState.isRailExtended ? 280 : 72,
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(
                  color: theme.colorScheme.outline.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: SizedBox(
                  height: constraints.maxHeight,
                  child: NavigationRail(
                    extended: navState.isRailExtended,
                    minWidth: 72,
                    minExtendedWidth: 280,
                    selectedIndex: AppNavigationItem.values.indexOf(navState.selectedItem),
                    onDestinationSelected: (index) {
                      navState.selectItem(AppNavigationItem.values[index]);
                    },
                    labelType: NavigationRailLabelType.none,
                    leading: _buildRailHeader(context),
                    trailing: _buildRailFooter(context),
                    destinations: AppNavigationItem.values.map((item) {
                      return NavigationRailDestination(
                        icon: Icon(item.iconOutlined),
                        selectedIcon: Icon(item.iconFilled),
                        label: Text(item.label),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
          ),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(child: widget.child),
        ],
      ),
      floatingActionButton: widget.floatingActionButton,
      floatingActionButtonLocation: widget.floatingActionButtonLocation,
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final theme = Theme.of(context);
    final navState = widget.navigationState;

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            _buildDrawerHeader(context),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  ...AppNavigationItem.values.map((item) {
                    final isSelected = item == navState.selectedItem;
                    return _DrawerItem(
                      item: item,
                      isSelected: isSelected,
                      onTap: () {
                        navState.selectItem(item);
                        Navigator.pop(context);
                      },
                    );
                  }),
                ],
              ),
            ),
            _buildDrawerFooter(context),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawerHeader(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceLG),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(AppTheme.spaceSM),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppTheme.radiusMD),
            ),
            child: Icon(
              Icons.waves_outlined,
              size: 28,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: AppTheme.spaceMD),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SeismoPattern',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Sismik Risk Analizi',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerFooter(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(AppTheme.spaceMD),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: theme.colorScheme.outline.withValues(alpha: 0.2),
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          Text(
            'v1.0.0',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppTheme.spaceXS),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Veri: ',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                'GCMT, AFAD, KOERI',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRailHeader(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppTheme.spaceMD),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(AppTheme.spaceMD),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(AppTheme.radiusMD),
            ),
            child: Icon(
              Icons.waves_outlined,
              size: 28,
              color: theme.colorScheme.primary,
            ),
          ),
          if (widget.navigationState.isRailExtended) ...[
            const SizedBox(height: AppTheme.spaceSM),
            Text(
              'SeismoPattern',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            Text(
              'Sismik Risk Analizi',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRailFooter(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(top: AppTheme.spaceMD),
      child: Column(
        children: [
          const Divider(),
          if (widget.navigationState.isRailExtended) ...[
            Text(
              'v1.0.0',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppTheme.spaceXS),
            Text(
              'Veri: GCMT, AFAD, KOERI',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ],
      ),
    );
  }
}

/// Drawer öğesi
class _DrawerItem extends StatelessWidget {
  final AppNavigationItem item;
  final bool isSelected;
  final VoidCallback onTap;

  const _DrawerItem({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant;

    return ListTile(
      leading: Icon(
        isSelected ? item.iconFilled : item.iconOutlined,
        color: color,
      ),
      title: Text(
        item.label,
        style: theme.textTheme.titleSmall?.copyWith(
          color: color,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      selected: isSelected,
      selectedTileColor: theme.colorScheme.primary.withValues(alpha: 0.1),
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMD),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceMD,
        vertical: AppTheme.spaceXS,
      ),
    );
  }
}

/// Navigasyon sağlayıcısı
class NavigationProvider extends InheritedNotifier<NavigationState> {
  const NavigationProvider({
    super.key,
    required super.notifier,
    required super.child,
  });

  static NavigationState of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<NavigationProvider>()!
        .notifier!;
  }
}