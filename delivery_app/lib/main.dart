import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/delivery_auth_provider.dart';
import 'providers/delivery_data_provider.dart';
import 'screens/delivery_login_screen.dart';
import 'screens/delivery_shell.dart';
import 'services/api_config.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiConfig.loadSavedUrl();
  runApp(const SmartBiteDeliveryApp());
}

class SmartBiteDeliveryApp extends StatelessWidget {
  const SmartBiteDeliveryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DeliveryAuthProvider()..restoreSession()),
        ChangeNotifierProxyProvider<DeliveryAuthProvider, DeliveryDataProvider>(
          create: (ctx) => DeliveryDataProvider(ctx.read<DeliveryAuthProvider>().api),
          update: (ctx, auth, prev) => prev ?? DeliveryDataProvider(auth.api),
        ),
      ],
      child: MaterialApp(
        title: 'SmartBite Delivery',
        debugShowCheckedModeBanner: false,
        theme: DeliveryTheme.lightTheme,
        home: Consumer<DeliveryAuthProvider>(
          builder: (context, auth, _) {
            if (auth.isInitializing) {
              return Scaffold(
                backgroundColor: DeliveryTheme.background,
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset('assets/branding/smartbite_lockup.png', height: 96),
                      const SizedBox(height: 16),
                      const CircularProgressIndicator(color: DeliveryTheme.primaryGreen),
                    ],
                  ),
                ),
              );
            }
            if (auth.isAuthenticated) {
              return const DeliveryShell();
            }
            return const DeliveryLoginScreen();
          },
        ),
      ),
    );
  }
}
