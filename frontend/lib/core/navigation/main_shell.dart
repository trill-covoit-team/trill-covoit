import 'package:flutter/material.dart';
import 'package:trill_covoit/core/theme/tokens.dart';
import 'package:trill_covoit/features/user/user_profile_screen.dart';

class MainShell extends StatefulWidget {
  static const int _tabCount = 4;

  final int initialIndex;
  final VoidCallback? onLogout;

  const MainShell({super.key, this.initialIndex = 0, this.onLogout})
    : assert(initialIndex >= 0 && initialIndex < _tabCount);

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _currentIndex;
  late final Set<int> _visitedTabs;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _visitedTabs = {_currentIndex};
  }

  void _onDestinationSelected(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
      _visitedTabs.add(index);
    });
  }

  Widget _buildTab(int index) {
    return switch (index) {
      0 => const _PlaceholderTab(
        title: 'Rechercher',
        icon: Icons.search_outlined,
        subtitle: 'La recherche de trajets arrive prochainement.',
      ),
      1 => const _PlaceholderTab(
        title: 'Publier',
        icon: Icons.add_circle_outline,
        subtitle: 'La publication d\'un trajet arrive prochainement.',
      ),
      2 => const _PlaceholderTab(
        title: 'Mes trajets',
        icon: Icons.directions_car_outlined,
        subtitle: 'Le suivi de vos trajets arrive prochainement.',
      ),
      3 => UserProfileScreen(onLogout: widget.onLogout),
      _ => const SizedBox.shrink(),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: List<Widget>.generate(
          MainShell._tabCount,
          (index) => _visitedTabs.contains(index)
              ? _buildTab(index)
              : const SizedBox.shrink(),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: _onDestinationSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.search_outlined),
            selectedIcon: Icon(Icons.search),
            label: 'Rechercher',
          ),
          NavigationDestination(
            icon: Icon(Icons.add_circle_outline),
            selectedIcon: Icon(Icons.add_circle),
            label: 'Publier',
          ),
          NavigationDestination(
            icon: Icon(Icons.directions_car_outlined),
            selectedIcon: Icon(Icons.directions_car),
            label: 'Mes trajets',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _PlaceholderTab extends StatelessWidget {
  final String title;
  final IconData icon;
  final String subtitle;

  const _PlaceholderTab({
    required this.title,
    required this.icon,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.s24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpace.s16),
                decoration: BoxDecoration(
                  color: colors.secondaryContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 36, color: colors.onSecondaryContainer),
              ),
              const SizedBox(height: AppSpace.s16),
              Text(
                'Bientôt disponible',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.s8),
              Text(
                subtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurface.withValues(alpha: 0.65),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
