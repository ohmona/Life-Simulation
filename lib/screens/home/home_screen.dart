import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_project/data/game_data.dart';
import 'package:flutter_project/screens/home/home_controller.dart';
import 'package:flutter_project/screens/home/tabs/adventure_tab.dart';
import 'package:flutter_project/screens/home/tabs/dashboard_tab.dart';
import 'package:flutter_project/screens/home/tabs/characters_tab.dart';
import 'package:flutter_project/screens/home/tabs/shop_tab.dart';
import 'package:flutter_project/screens/home/widgets/player_header.dart';

import '../debug_screen.dart';
import '../spawn_debug_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.game});
  final GameData game;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => HomeController(game: game),
      child: const _HomeScaffold(),
    );
  }
}

class _HomeScaffold extends StatefulWidget {
  const _HomeScaffold();

  @override
  State<_HomeScaffold> createState() => _HomeScaffoldState();
}

class _HomeScaffoldState extends State<_HomeScaffold>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  Timer? _enemyTimer;


  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _enemyTimer?.cancel();
    _tabs.dispose();
    super.dispose();
  }


  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Life Simulation', style: theme.textTheme.titleLarge),
            const SizedBox(height: 2),
            Text('Dashboard · Adventure · Characters · Shop',
                style: theme.textTheme.labelMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: false,
          tabs: const [
            Tab(icon: Icon(Icons.dashboard_customize), text: 'Dashboard'),
            Tab(icon: Icon(Icons.explore), text: 'Adventure'),
            Tab(icon: Icon(Icons.groups_2), text: 'Actors'),
            Tab(icon: Icon(Icons.storefront), text: 'Shop'),
          ],
        ),
        actions: [
          if (kDebugMode)
            Builder(
              builder: (context) {
                return IconButton(
                  tooltip: 'Debug',
                  icon: const Icon(Icons.developer_mode),
                  onPressed: () {
                    final c = context.read<HomeController>();
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => DebugScreen(controller: c)),
                    );
                  },
                );
              },
            ),
          if (kDebugMode)
            Builder(builder: (context) {
              return IconButton(
                tooltip: 'Spawn Debugger',
                icon: const Icon(Icons.schedule_outlined),
                onPressed: () {
                  final c = context.read<HomeController>();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SpawnDebugScreen(controller: c)),
                  );
                },
              );
            }),
        ],
      ),
      body: const Column(
        children: [
          PlayerHeader(),
          Divider(height: 1),
          Expanded(child: _TabContent()),
        ],
      ),
    );
  }
}

class _TabContent extends StatelessWidget {
  const _TabContent();

  @override
  Widget build(BuildContext context) {
    // Get HomeController via Provider (if you use Provider)
    final controller = context.watch<HomeController>();

    // Use the TabController from _HomeScaffoldState instead of DefaultTabController
    final parent = context.findAncestorStateOfType<_HomeScaffoldState>();
    assert(parent != null, '_TabContent must be under _HomeScaffoldState');
    final tabs = parent!._tabs;

    return TabBarView(
      controller: tabs,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        DashboardTab(controller: controller),
        AdventureTab(controller: controller),
        CharactersTab(controller: controller),
        ShopTab(controller: controller),
      ],
    );
  }
}
