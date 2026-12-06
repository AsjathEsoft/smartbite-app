import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/admin_auth_provider.dart';
import '../providers/admin_data_provider.dart';
import '../theme/app_theme.dart';
import 'categories_screen.dart';
import 'dashboard_screen.dart';
import 'orders_screen.dart';
import 'products_screen.dart';
import 'users_screen.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _tab = 0;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AdminDataProvider>().loadAll();
    });
    _refreshTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted) {
        context.read<AdminDataProvider>().loadAll();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _showChangePasswordDialog(BuildContext context) {
    final auth = context.read<AdminAuthProvider>();
    final curCtrl = TextEditingController();
    final newCtrl = TextEditingController();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Admin Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: curCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current Password'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New Password (min 6 chars)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              try {
                await auth.api.post('/admin/auth/change-password', body: {
                  'current_password': curCtrl.text,
                  'new_password': newCtrl.text,
                });
                if (ctx.mounted) Navigator.pop(ctx);
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Admin password updated.'),
                    backgroundColor: AdminTheme.successGreen,
                  ),
                );
              } catch (e) {
                messenger.showSnackBar(
                  SnackBar(content: Text(e.toString()), backgroundColor: AdminTheme.errorRed),
                );
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  void _showProfileDialog(BuildContext context) {
    final auth = context.read<AdminAuthProvider>();
    final user = auth.user;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Administrator Account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${user?['full_name'] ?? 'SmartBite Admin'}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
            const SizedBox(height: 4),
            Text('${user?['email'] ?? ''}', style: const TextStyle(color: AdminTheme.secondaryText)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AdminTheme.softPeach,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Role: ${user?['role'] ?? 'ADMIN'}',
                style: const TextStyle(
                  color: AdminTheme.primaryOrange,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _showChangePasswordDialog(context);
            },
            child: const Text('Change Password'),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminTheme.errorRed),
            onPressed: () {
              Navigator.pop(ctx);
              auth.logout();
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const screens = [
      DashboardScreen(),
      ProductsScreen(),
      CategoriesScreen(),
      OrdersScreen(),
      UsersScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AdminTheme.adminAccent,
        titleSpacing: 16,
        title: Row(
          children: [
            Image.asset('assets/branding/smartbite_symbol.png', height: 28, fit: BoxFit.contain),
            Container(
              height: 20,
              width: 1,
              margin: const EdgeInsets.symmetric(horizontal: 10),
              color: Colors.white24,
            ),
            const Text.rich(
              TextSpan(
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                children: [
                  TextSpan(text: 'Smart', style: TextStyle(color: Colors.white)),
                  TextSpan(text: 'Bite', style: TextStyle(color: AdminTheme.primaryOrange)),
                  TextSpan(
                    text: ' Admin',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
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
            onPressed: () => context.read<AdminDataProvider>().loadAll(),
          ),
          IconButton(
            tooltip: 'Profile & Logout',
            icon: const Icon(Icons.person_outline_rounded),
            onPressed: () => _showProfileDialog(context),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: IndexedStack(index: _tab, children: screens),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AdminTheme.border)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.grid_view_outlined), label: 'Dashboard'),
            NavigationDestination(icon: Icon(Icons.room_service_outlined), label: 'Products'),
            NavigationDestination(icon: Icon(Icons.account_tree_outlined), label: 'Categories'),
            NavigationDestination(icon: Icon(Icons.assignment_outlined), label: 'Orders'),
            NavigationDestination(icon: Icon(Icons.people_outline), label: 'Users'),
          ],
        ),
      ),
    );
  }
}
