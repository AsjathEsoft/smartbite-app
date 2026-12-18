import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/delivery_auth_provider.dart';
import '../providers/delivery_data_provider.dart';
import '../theme/app_theme.dart';
import 'active_delivery_screen.dart';
import 'assigned_orders_screen.dart';
import 'dashboard_screen.dart';
import 'delivery_history_screen.dart';
import 'delivery_profile_screen.dart';

class DeliveryShell extends StatefulWidget {
  const DeliveryShell({super.key});

  @override
  State<DeliveryShell> createState() => _DeliveryShellState();
}

class _DeliveryShellState extends State<DeliveryShell> {
  int _tab = 0;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<DeliveryAuthProvider>();
      final data = context.read<DeliveryDataProvider>();
      data.setDeliveryPersonId((auth.user?['id'] ?? '').toString());
      data.loadAll();
    });
    _refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) {
        context.read<DeliveryDataProvider>().loadAll(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<DeliveryDataProvider>();
    final pendingCount = data.assignments
        .where((a) => a.assignmentStatus == 'ASSIGNED')
        .length;

    const screens = [
      DashboardScreen(),
      AssignedOrdersScreen(),
      ActiveDeliveryScreen(),
      DeliveryHistoryScreen(),
      DeliveryProfileScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: DeliveryTheme.primaryGreen,
        titleSpacing: 16,
        title: Row(
          children: [
            Image.asset(
              'assets/branding/smartbite_symbol_white.png',
              height: 28,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 10),
            const Text.rich(
              TextSpan(
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
                children: [
                  TextSpan(
                    text: 'Smart',
                    style: TextStyle(color: Colors.white),
                  ),
                  TextSpan(
                    text: 'Bite',
                    style: TextStyle(color: DeliveryTheme.primaryOrange),
                  ),
                  TextSpan(
                    text: ' Delivery',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w500,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => context.read<DeliveryDataProvider>().loadAll(),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(index: _tab, children: screens),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: DeliveryTheme.border)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.grid_view_outlined),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: pendingCount > 0,
                backgroundColor: DeliveryTheme.primaryOrange,
                label: Text('$pendingCount'),
                child: const Icon(Icons.assignment_outlined),
              ),
              label: 'Assigned',
            ),
            const NavigationDestination(
              icon: Icon(Icons.delivery_dining_outlined),
              label: 'Active',
            ),
            const NavigationDestination(
              icon: Icon(Icons.history_rounded),
              label: 'History',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}
