import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/customer_auth_provider.dart';
import '../providers/customer_data_provider.dart';
import '../services/api_config.dart';
import '../theme/app_theme.dart';
import '../widgets/server_settings_dialog.dart';
import 'customer_register_screen.dart';

class CustomerLoginScreen extends StatefulWidget {
  const CustomerLoginScreen({super.key});

  @override
  State<CustomerLoginScreen> createState() => _CustomerLoginScreenState();
}

class _CustomerLoginScreenState extends State<CustomerLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final auth = context.read<CustomerAuthProvider>();
    await auth.login(_emailCtrl.text, _passCtrl.text);
  }

  Future<void> _openServerSettings() async {
    final auth = context.read<CustomerAuthProvider>();
    final data = context.read<CustomerDataProvider>();
    await showServerSettingsDialog(
      context,
      onSaveUrl: (url) => auth.updateServerUrl(
        url,
        onServerChanged: data.clearAllForServerSwitch,
      ),
      onResetDefault: () => auth.resetServerUrl(
        onServerChanged: data.clearAllForServerSwitch,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<CustomerAuthProvider>();
    final busy = auth.isBusy;

    return Scaffold(
      backgroundColor: CustomerTheme.cream,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                    'assets/branding/smartbite_lockup.png',
                    height: 116,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Good Food. Quick Delivery.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: CustomerTheme.secondaryText,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Welcome Back',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: CustomerTheme.charcoal,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Sign in to order fresh Sri Lankan & fast-food favourites.',
                              style: TextStyle(fontSize: 13, color: CustomerTheme.secondaryText),
                            ),
                            const SizedBox(height: 18),
                            if (auth.error != null)
                              Container(
                                padding: const EdgeInsets.all(12),
                                margin: const EdgeInsets.only(bottom: 14),
                                decoration: BoxDecoration(
                                  color: CustomerTheme.errorRed.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: CustomerTheme.errorRed.withValues(alpha: 0.3),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      auth.error!,
                                      style: const TextStyle(
                                          color: CustomerTheme.errorRed, fontSize: 13),
                                    ),
                                    if (auth.isConnectionError) ...[
                                      const SizedBox(height: 8),
                                      Wrap(
                                        spacing: 8,
                                        children: [
                                          TextButton.icon(
                                            style: TextButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 8),
                                            ),
                                            onPressed: busy ? null : _submit,
                                            icon: const Icon(Icons.refresh, size: 16),
                                            label: const Text('Retry'),
                                          ),
                                          TextButton.icon(
                                            style: TextButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 8),
                                            ),
                                            onPressed: _openServerSettings,
                                            icon: const Icon(Icons.dns_outlined, size: 16),
                                            label: const Text('Server Settings'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            TextFormField(
                              controller: _emailCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Email Address',
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                              keyboardType: TextInputType.emailAddress,
                              validator: (v) {
                                if (v == null || v.trim().isEmpty || !v.contains('@')) {
                                  return 'Enter a valid email address';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _passCtrl,
                              obscureText: _obscure,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon: const Icon(Icons.lock_outline),
                                suffixIcon: IconButton(
                                  icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                                  onPressed: () => setState(() => _obscure = !_obscure),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) return 'Enter your password';
                                return null;
                              },
                            ),
                            const SizedBox(height: 20),
                            FilledButton(
                              onPressed: busy ? null : _submit,
                              child: busy
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text(
                                      'Sign In',
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextButton(
                    onPressed: busy
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(builder: (_) => const CustomerRegisterScreen()),
                            );
                          },
                    child: const Text(
                      'New to SmartBite? Create a Customer Account',
                      style: TextStyle(
                        color: CustomerTheme.primaryOrange,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Center(
                    child: TextButton.icon(
                      onPressed: busy ? null : _openServerSettings,
                      icon: const Icon(Icons.dns_outlined,
                          size: 16, color: CustomerTheme.secondaryText),
                      label: Text(
                        'Server Connection Settings (${ApiConfig.displayHost})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: CustomerTheme.secondaryText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
