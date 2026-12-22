import 'package:flutter/material.dart';
import 'package:trill_covoit/features/trips/create_trip_screen.dart';
import 'package:trill_covoit/features/trips/my_trips_screen.dart';
import 'package:trill_covoit/features/trips/search_trips_screen.dart';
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
      0 => const SearchTripsScreen(),
      1 => const CreateTripScreen(),
      2 => const MyTripsScreen(),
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
