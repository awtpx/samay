import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/state/app_controller.dart';
import '../../core/widgets/atom_background.dart';
import '../../core/widgets/floating_tab_bar.dart';
import '../admin/admin_screen.dart';
import 'assets_screen.dart';
import 'deadlines_screen.dart';
import 'members_screen.dart';
import 'profile_screen.dart';

class TabsShell extends StatefulWidget {
  const TabsShell({super.key});

  @override
  State<TabsShell> createState() => _TabsShellState();
}

class _TabsShellState extends State<TabsShell>
    with SingleTickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _entranceController;
  late final Animation<double> _entranceFade;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..forward();
    _entranceFade = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _onSelectTab(int next) {
    if (next == _index) return;
    setState(() => _index = next);
    _pageController.animateToPage(
      next,
      duration: const Duration(milliseconds: 280),
      curve: const Cubic(0, 0, 0.2, 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppController>();
    final tokens = app.tokens;
    final screens = <Widget>[
      const DeadlinesScreen(),
      const AssetsScreen(),
      if (app.canPublish)
        AdminScreen(
          embedded: true,
          onBack: () => _onSelectTab(0),
        ),
      const MembersScreen(),
      ProfileScreen(
        onOpenAdminPanel: app.canPublish ? () => _onSelectTab(2) : null,
      ),
    ];

    final maxIdx = screens.length - 1;
    if (_index > maxIdx) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _index = maxIdx);
        if (_pageController.hasClients) {
          _pageController.jumpToPage(maxIdx);
        }
      });
    }

    return Scaffold(
      backgroundColor: tokens.canvas,
      body: Stack(
        children: [
          const AtomBackground(),
          FadeTransition(
            opacity: _entranceFade,
            child: PageView(
              controller: _pageController,
              onPageChanged: (page) {
                if (page != _index) {
                  setState(() => _index = page);
                }
              },
              children: [
                for (var i = 0; i < screens.length; i += 1)
                  _KeepAliveTab(
                    child: _SlideFadeTabContent(
                      controller: _pageController,
                      pageIndex: i,
                      activeIndex: _index,
                      child: screens[i],
                    ),
                  ),
              ],
            ),
          ),
          FloatingTabBar(
            currentIndex: _index,
            onSelectTab: _onSelectTab,
          ),
        ],
      ),
    );
  }
}

class _SlideFadeTabContent extends StatelessWidget {
  const _SlideFadeTabContent({
    required this.controller,
    required this.pageIndex,
    required this.activeIndex,
    required this.child,
  });

  final PageController controller;
  final int pageIndex;
  final int activeIndex;
  final Widget child;

  double _computeOpacity() {
    if (!controller.hasClients || !controller.position.haveDimensions) {
      return pageIndex == activeIndex ? 1.0 : 0.0;
    }
    final currentPage = controller.page ?? activeIndex.toDouble();
    final distance = (currentPage - pageIndex).abs().clamp(0.0, 1.0);
    // Smoothly fades the incoming tab in (0 -> 1) alongside the horizontal slide.
    return Curves.easeOut.transform((1.0 - distance).clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, innerChild) {
        return Opacity(
          opacity: _computeOpacity(),
          child: innerChild,
        );
      },
      child: child,
    );
  }
}

class _KeepAliveTab extends StatefulWidget {
  const _KeepAliveTab({required this.child});

  final Widget child;

  @override
  State<_KeepAliveTab> createState() => _KeepAliveTabState();
}

class _KeepAliveTabState extends State<_KeepAliveTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
