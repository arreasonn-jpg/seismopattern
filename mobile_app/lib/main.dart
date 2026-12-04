import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config.dart';
import 'providers/app_provider.dart';
import 'screens/about_screen.dart';
import 'screens/analyze_screen.dart';
import 'screens/home_screen.dart';
import 'screens/live_screen.dart';
import 'screens/map_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/zone_compare_screen.dart';
import 'screens/zone_detail_screen.dart';
import 'screens/zones_screen.dart';
import 'theme/index.dart';
import 'navigation/app_navigation.dart';
import 'widgets/responsive_layout.dart' show navigatorKey;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppConfig.load();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AppProvider()..loadInitialData()),
        ChangeNotifierProvider(create: (_) => NavigationState()),
      ],
      child: const SeismoPatternApp(),
    ),
  );
}

class SeismoPatternApp extends StatelessWidget {
  const SeismoPatternApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SeismoPattern',
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.dark, // Default to dark for scientific dashboard
      home: const RootShell(),
      routes: {
        '/home': (_) => const HomeScreen(),
        '/zones': (_) => const ZonesScreen(),
        '/map': (_) => const MapScreen(),
        '/live': (_) => const LiveScreen(),
        '/analyze': (_) => const AnalyzeScreen(),
        '/compare': (context) => ZoneCompareScreen(
          zones: context.read<AppProvider>().zones,
        ),
        '/settings': (_) => const SettingsScreen(),
        '/about': (_) => const AboutScreen(),
      },
      onGenerateRoute: (settings) {
        if (settings.name == '/zone-detail') {
          final args = settings.arguments as Map<String, dynamic>?;
          return MaterialPageRoute(
            builder: (context) {
              final zoneId = args?['zoneId']?.toString();
              final zone = context.read<AppProvider>().zones.cast<dynamic>().firstWhere(
                (item) => item.id == zoneId,
                orElse: () => null,
              );
              if (zone == null) {
                return const Scaffold(
                  body: Center(child: Text('Bölge bulunamadı.')),
                );
              }
              return ZoneDetailScreen(zone: zone);
            },
          );
        }
        return null;
      },
    );
  }
}

class RootShell extends StatefulWidget {
  const RootShell({super.key});

  @override
  State<RootShell> createState() => _RootShellState();
}

class _RootShellState extends State<RootShell> {
  late NavigationState _navState;
  AppProvider? _prov;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _navState = context.read<NavigationState>();
    
    final prov = context.read<AppProvider>();
    if (_prov != prov) {
      _prov?.removeListener(_handleTabRequest);
      _prov = prov;
      prov.addListener(_handleTabRequest);
    }
  }

  void _handleTabRequest() {
    final prov = _prov;
    if (prov == null) return;
    if (prov.desiredTabIndex != 0) {
      final items = AppNavigationItem.values;
      if (prov.desiredTabIndex < items.length) {
        _navState.selectItem(items[prov.desiredTabIndex]);
        prov.consumeTabRequest();
      }
    }
  }

  @override
  void dispose() {
    _prov?.removeListener(_handleTabRequest);
    super.dispose();
  }

  Widget _buildScreenForItem(AppNavigationItem item) {
    switch (item) {
      case AppNavigationItem.home:
        return const HomeScreen();
      case AppNavigationItem.zones:
        return const ZonesScreen();
      case AppNavigationItem.map:
        return const MapScreen();
      case AppNavigationItem.live:
        return const LiveScreen();
      case AppNavigationItem.analyze:
        return const AnalyzeScreen();
      case AppNavigationItem.compare:
        return ZoneCompareScreen(zones: context.read<AppProvider>().zones);
      case AppNavigationItem.settings:
        return const SettingsScreen();
      case AppNavigationItem.about:
        return const AboutScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return NavigationProvider(
      notifier: _navState,
      child: AnimatedBuilder(
        animation: _navState,
        builder: (context, _) {
          return ResponsiveNavigationScaffold(
            navigationState: _navState,
            onRefresh: () => context.read<AppProvider>().refreshAll(),
            child: _buildScreenForItem(_navState.selectedItem),
          );
        },
      ),
    );
  }
}
