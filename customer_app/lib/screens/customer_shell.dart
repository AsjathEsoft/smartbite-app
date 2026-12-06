import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/customer_auth_provider.dart';
import '../providers/customer_data_provider.dart';
import '../theme/app_theme.dart';
import 'cart_screen.dart';
import 'home_screen.dart';
import 'menu_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';

class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> with WidgetsBindingObserver {
  int _tab = 0;
  String _menuSearchSeed = '';
  String _menuCategorySeed = '';
  bool _menuOffersOnlySeed = false;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<CustomerAuthProvider>();
      final data = context.read<CustomerDataProvider>();
      data.setCustomerId(auth.customerId);
      data.loadAll();
    });
    _refreshTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (mounted) {
        context.read<CustomerDataProvider>().loadAll(silent: true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<CustomerDataProvider>().loadAll(silent: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _switchTab(int index, {String? search, String? categoryId, bool? offersOnly}) {
    setState(() {
      _tab = index;
      if (search != null) _menuSearchSeed = search;
      if (categoryId != null) _menuCategorySeed = categoryId;
      if (offersOnly != null) _menuOffersOnlySeed = offersOnly;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartCount = context.watch<CustomerDataProvider>().cartItemCount;
    const titles = ['SmartBite', 'Menu', 'Cart', 'My Orders', 'Profile'];

    final screens = [
      HomeScreen(
        onOpenMenu: ({String? search, String? categoryId, bool offersOnly = false}) =>
            _switchTab(1,
                search: search ?? '', categoryId: categoryId ?? '', offersOnly: offersOnly),
        onOpenCart: () => _switchTab(2),
      ),
      MenuScreen(
        key: ValueKey('menu_${_menuSearchSeed}_${_menuCategorySeed}_$_menuOffersOnlySeed'),
        initialSearch: _menuSearchSeed,
        initialCategoryId: _menuCategorySeed,
        initialOffersOnly: _menuOffersOnlySeed,
      ),
      CartScreen(onOrderPlaced: () => _switchTab(3)),
      const CustomerOrdersScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      appBar: _tab == 0
          ? AppBar(
              backgroundColor: CustomerTheme.cream,
              foregroundColor: CustomerTheme.deepNavy,
              titleSpacing: 16,
              title: Row(
                children: [
                  Image.asset('assets/branding/smartbite_symbol.png', height: 30, fit: BoxFit.contain),
                  const SizedBox(width: 8),
                  const Text.rich(
                    TextSpan(
                      style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                      children: [
                        TextSpan(text: 'Smart', style: TextStyle(color: CustomerTheme.deepNavy)),
                        TextSpan(text: 'Bite', style: TextStyle(color: CustomerTheme.primaryOrange)),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh_rounded, color: CustomerTheme.deepNavy),
                  onPressed: () => context.read<CustomerDataProvider>().loadAll(),
                ),
                const SizedBox(width: 4),
              ],
            )
          : AppBar(
              backgroundColor: CustomerTheme.primaryOrange,
              foregroundColor: Colors.white,
              title: Text(titles[_tab], style: const TextStyle(fontWeight: FontWeight.w700)),
              actions: [
                IconButton(
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: () => context.read<CustomerDataProvider>().loadAll(),
                ),
              ],
            ),
      body: IndexedStack(index: _tab, children: screens),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: CustomerTheme.border)),
        ),
        child: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) => _switchTab(i),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(Icons.restaurant_menu_outlined),
              label: 'Menu',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: cartCount > 0,
                backgroundColor: CustomerTheme.actionGreen,
                label: Text('$cartCount'),
                child: const Icon(Icons.shopping_cart_outlined),
              ),
              label: 'Cart',
            ),
            const NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              label: 'My Orders',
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
