import 'package:flutter/material.dart';
import '../services/api_config.dart';
import '../theme/app_theme.dart';

Future<void> showServerSettingsDialog(
  BuildContext context, {
  required Future<void> Function(String url) onSaveUrl,
  required Future<void> Function() onResetDefault,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ServerSettingsDialog(
      onSaveUrl: onSaveUrl,
      onResetDefault: onResetDefault,
    ),
  );
}

class _ServerSettingsDialog extends StatefulWidget {
  const _ServerSettingsDialog({
    required this.onSaveUrl,
    required this.onResetDefault,
  });

  final Future<void> Function(String url) onSaveUrl;
  final Future<void> Function() onResetDefault;

  @override
  State<_ServerSettingsDialog> createState() => _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends State<_ServerSettingsDialog> {
  late final TextEditingController _urlCtrl;
  bool _testing = false;
  bool _saving = false;
  ConnectionTestResult? _result;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: ApiConfig.baseUrl);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _testing = true;
      _result = null;
    });
    final res = await ApiConfig.testConnection(_urlCtrl.text);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _result = res;
    });
  }

  Future<void> _save() async {
    final normalized = ApiConfig.validateAndNormalize(_urlCtrl.text);
    if (normalized == null) {
      setState(() {
        _result = const ConnectionTestResult(
          ok: false,
          title: 'Invalid Server URL',
          detail: 'Use http://<PC-IP>:18081/api/v1 or an https:// backend URL.',
        );
      });
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.onSaveUrl(normalized);
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Server URL saved: $normalized'),
          backgroundColor: CustomerTheme.successGreen,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resetToEmulator() async {
    setState(() => _saving = true);
    try {
      await widget.onResetDefault();
      if (!mounted) return;
      _urlCtrl.text = ApiConfig.emulatorDefaultUrl;
      setState(() {
        _result = const ConnectionTestResult(
          ok: true,
          title: 'Reset to Emulator Default',
          detail: 'Server set to ${ApiConfig.emulatorDefaultUrl}.',
        );
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.dns_outlined, color: CustomerTheme.primaryOrange, size: 22),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Server Connection Settings',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _urlCtrl,
              keyboardType: TextInputType.url,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Backend Server URL',
                hintText: 'http://192.168.1.10:18081/api/v1',
                prefixIcon: Icon(Icons.link_rounded),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Physical phone: http://<PC-Wi-Fi-IP>:18081/api/v1\nEmulator: http://10.0.2.2:18081/api/v1',
              style: TextStyle(fontSize: 11.5, color: CustomerTheme.secondaryText, height: 1.4),
            ),
            const SizedBox(height: 12),
            if (_result != null)
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: _result!.ok
                      ? CustomerTheme.successGreen.withValues(alpha: 0.1)
                      : CustomerTheme.errorRed.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _result!.ok
                        ? CustomerTheme.successGreen.withValues(alpha: 0.35)
                        : CustomerTheme.errorRed.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _result!.title,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        color: _result!.ok ? CustomerTheme.successGreen : CustomerTheme.errorRed,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _result!.detail,
                      style: const TextStyle(fontSize: 12, color: CustomerTheme.charcoal),
                    ),
                  ],
                ),
              ),
            OutlinedButton.icon(
              onPressed: _testing || _saving ? null : _testConnection,
              icon: _testing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.wifi_tethering_rounded, size: 18),
              label: Text(_testing ? 'Testing Connection...' : 'Test Connection'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: _testing || _saving ? null : _resetToEmulator,
              child: const Text('Reset to Emulator Default'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: CustomerTheme.primaryOrange),
          onPressed: _saving || _testing ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
