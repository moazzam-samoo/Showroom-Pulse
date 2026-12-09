import 'package:flutter/material.dart';

import '../../state/app_state_scope.dart';
import '../theme/sp_colors.dart';
import '../theme/sp_tokens.dart';
import '../theme/sp_typography.dart';
import 'sp_demo_banner.dart';

class SpBottomNavShell extends StatefulWidget {
  const SpBottomNavShell({
    super.key,
    required this.homeBuilder,
    required this.reportsBuilder,
    required this.moreBuilder,
    this.onExitDemo,
  });

  final WidgetBuilder homeBuilder;
  final WidgetBuilder reportsBuilder;
  final WidgetBuilder moreBuilder;
  final VoidCallback? onExitDemo;

  @override
  State<SpBottomNavShell> createState() => _SpBottomNavShellState();
}

class _SpBottomNavShellState extends State<SpBottomNavShell> {
  final List<GlobalKey<NavigatorState>> _navKeys = List.generate(
    3,
    (_) => GlobalKey<NavigatorState>(),
  );
  bool _homeHandlesBack = false;

  @override
  Widget build(BuildContext context) {
    final controller = AppStateScope.of(context);
    final currentIndex = controller.currentWorkspace.activeTabIndex;

    return PopScope(
      canPop: currentIndex == 0 && !_homeHandlesBack,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final currentNav = _navKeys[currentIndex].currentState;
        if (currentNav != null && await currentNav.maybePop()) {
          return;
        }
        if (currentIndex != 0) {
          controller.setTabIndex(0);
        }
      },
      child: Scaffold(
        body: SafeArea(
          top: controller.isDemo,
          left: false,
          right: false,
          bottom: false,
          child: Column(
            children: [
              if (controller.isDemo)
                SpDemoBanner(
                  onExitDemo: widget.onExitDemo ?? controller.exitDemo,
                ),
              Expanded(
                child: IndexedStack(
                  index: currentIndex,
                  children: [
                    NotificationListener<NavigationNotification>(
                      onNotification: (notification) {
                        if (_homeHandlesBack != notification.canHandlePop) {
                          setState(() =>
                              _homeHandlesBack = notification.canHandlePop);
                        }
                        return true;
                      },
                      child: _TabNavigator(
                        navigatorKey: _navKeys[0],
                        builder: widget.homeBuilder,
                      ),
                    ),
                    _TabNavigator(
                      navigatorKey: _navKeys[1],
                      builder: widget.reportsBuilder,
                    ),
                    _TabNavigator(
                      navigatorKey: _navKeys[2],
                      builder: widget.moreBuilder,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            color: SpColors.white,
            border: Border(
              top: BorderSide(color: SpColors.borderSubtle),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: SpTokens.bottomNavHeight,
              child: Row(
                children: [
                  _NavTabItem(
                    label: 'Home',
                    icon: Icons.home_outlined,
                    selectedIcon: Icons.home_rounded,
                    selected: currentIndex == 0,
                    onTap: () => _onSelectTab(0, currentIndex, controller),
                  ),
                  _NavTabItem(
                    label: 'Reports',
                    icon: Icons.bar_chart_outlined,
                    selectedIcon: Icons.bar_chart_rounded,
                    selected: currentIndex == 1,
                    onTap: () => _onSelectTab(1, currentIndex, controller),
                  ),
                  _NavTabItem(
                    label: 'More',
                    icon: Icons.menu_rounded,
                    selectedIcon: Icons.menu_rounded,
                    selected: currentIndex == 2,
                    onTap: () => _onSelectTab(2, currentIndex, controller),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _onSelectTab(
    int tappedIndex,
    int currentIndex,
    dynamic controller,
  ) {
    if (tappedIndex == currentIndex) {
      _navKeys[tappedIndex].currentState?.popUntil((route) => route.isFirst);
      return;
    }
    controller.setTabIndex(tappedIndex);
  }
}

class _TabNavigator extends StatelessWidget {
  const _TabNavigator({
    required this.navigatorKey,
    required this.builder,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: navigatorKey,
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: builder,
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 3,
                decoration: BoxDecoration(
                  color: selected ? SpColors.cyan : Colors.transparent,
                  borderRadius: BorderRadius.circular(SpTokens.radiusFull),
                ),
              ),
              const SizedBox(height: SpTokens.space8),
              Icon(
                selected ? selectedIcon : icon,
                size: 24,
                color: selected ? SpColors.navy : SpColors.textSecondary,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: SpTypography.labelSm.copyWith(
                  color: selected ? SpColors.navy : SpColors.textSecondary,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
// Authored by: Moazzam Samoo
