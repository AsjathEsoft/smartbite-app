import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'database/local_database.dart';
import 'providers/customer_auth_provider.dart';
import 'providers/customer_data_provider.dart';
import 'screens/customer_login_screen.dart';
import 'screens/customer_shell.dart';
import 'services/api_config.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiConfig.loadSavedUrl();
  runApp(const SmartBiteCustomerApp());
}

class SmartBiteCustomerApp extends StatelessWidget {
  const SmartBiteCustomerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final localDb = CustomerLocalDatabase();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => CustomerAuthProvider()..restoreSession()),
        ChangeNotifierProxyProvider<CustomerAuthProvider, CustomerDataProvider>(
          create: (ctx) => CustomerDataProvider(ctx.read<CustomerAuthProvider>().api, localDb),
          update: (ctx, auth, prev) {
            final provider = prev ?? CustomerDataProvider(auth.api, localDb);
            provider.setCustomerId(auth.customerId);
            return provider;
          },
        ),
      ],
      child: MaterialApp(
        title: 'SmartBite Customer',
        debugShowCheckedModeBanner: false,
        theme: CustomerTheme.lightTheme,
        home: Consumer<CustomerAuthProvider>(
          builder: (context, auth, _) {
            if (auth.isInitializing) {
              return Scaffold(
                backgroundColor: CustomerTheme.cream,
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset('assets/branding/smartbite_lockup.png', height: 100),
                      const SizedBox(height: 12),
                      const Text(
                        'Good Food. Quick Delivery.',
                        style: TextStyle(color: CustomerTheme.secondaryText, fontSize: 13),
                      ),
                      const SizedBox(height: 18),
                      const CircularProgressIndicator(color: CustomerTheme.primaryOrange),
                    ],
                  ),
                ),
              );
            }
            if (auth.isAuthenticated) {
              return const CustomerShell();
            }
            return const CustomerLoginScreen();
          },
        ),
      ),
    );
  }
}
