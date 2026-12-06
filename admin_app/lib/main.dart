import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/admin_auth_provider.dart';
import 'providers/admin_data_provider.dart';
import 'screens/admin_login_screen.dart';
import 'screens/admin_shell.dart';
import 'services/api_config.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ApiConfig.loadSavedUrl();
  runApp(const SmartBiteAdminApp());
}

class SmartBiteAdminApp extends StatelessWidget {
  const SmartBiteAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AdminAuthProvider()..restoreSession()),
        ChangeNotifierProxyProvider<AdminAuthProvider, AdminDataProvider>(
          create: (ctx) => AdminDataProvider(ctx.read<AdminAuthProvider>().api),
          update: (ctx, auth, prev) => prev ?? AdminDataProvider(auth.api),
        ),
      ],
      child: MaterialApp(
        title: 'SmartBite Admin',
        debugShowCheckedModeBanner: false,
        theme: AdminTheme.lightTheme,
        home: Consumer<AdminAuthProvider>(
          builder: (context, auth, _) {
            if (auth.isInitializing) {
              return Scaffold(
                backgroundColor: AdminTheme.background,
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset('assets/branding/smartbite_lockup.png', height: 96),
                      const SizedBox(height: 16),
                      const CircularProgressIndicator(color: AdminTheme.adminAccent),
                    ],
                  ),
                ),
              );
            }
            if (auth.isAuthenticated) {
              return const AdminShell();
            }
            return const AdminLoginScreen();
          },
        ),
      ),
    );
  }
}
