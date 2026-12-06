import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/admin_models.dart';
import '../providers/admin_data_provider.dart';
import '../theme/app_theme.dart';

class UsersScreen extends StatefulWidget {
  const UsersScreen({super.key});

  @override
  State<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<UsersScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showDriverDialog({AdminUserItem? driver}) async {
    final nameCtrl = TextEditingController(text: driver?.fullName ?? '');
    final emailCtrl = TextEditingController(text: driver?.email ?? '');
    final phoneCtrl = TextEditingController(text: driver?.phoneNumber ?? '');
    final passCtrl = TextEditingController();
    bool isActive = driver?.isActive ?? true;
    bool isAvailable = driver?.isAvailable ?? true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(driver == null ? 'Create Delivery Rider' : 'Edit Delivery Rider'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Full Name'),
                ),
                const SizedBox(height: 10),
                if (driver == null) ...[
                  TextField(
                    controller: emailCtrl,
                    decoration: const InputDecoration(labelText: 'Email'),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Phone Number'),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 10),
                if (driver == null)
                  TextField(
                    controller: passCtrl,
                    decoration: const InputDecoration(labelText: 'Initial Password (min 8 chars)'),
                    obscureText: true,
                  ),
                if (driver != null) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Account Active'),
                    value: isActive,
                    onChanged: (v) => setDialogState(() => isActive = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Available for Orders'),
                    value: isAvailable,
                    onChanged: (v) => setDialogState(() => isAvailable = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final provider = context.read<AdminDataProvider>();
                bool ok;
                if (driver == null) {
                  ok = await provider.createDriver({
                    'full_name': nameCtrl.text.trim(),
                    'email': emailCtrl.text.trim().toLowerCase(),
                    'phone_number': phoneCtrl.text.trim(),
                    'initial_password': passCtrl.text,
                  });
                } else {
                  ok = await provider.updateDriver(driver.id, {
                    'full_name': nameCtrl.text.trim(),
                    'phone_number': phoneCtrl.text.trim(),
                    'is_active': isActive,
                    'is_available': isAvailable,
                  });
                }
                if (!ctx.mounted) return;
                if (ok) {
                  Navigator.pop(ctx);
                } else if (provider.error != null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(provider.error!), backgroundColor: AdminTheme.errorRed),
                  );
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = context.watch<AdminDataProvider>();

    return Column(
      children: [
        TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: 'Customers (${data.customers.length})'),
            Tab(text: 'Riders (${data.drivers.length})'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildCustomersList(data),
              _buildDriversList(data),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCustomersList(AdminDataProvider data) {
    if (data.customers.isEmpty) {
      return const Center(child: Text('No registered customers yet.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: data.customers.length,
      itemBuilder: (context, index) {
        final c = data.customers[index];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: SwitchListTile(
            title: Text(c.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${c.email}\n${c.phoneNumber}'),
            isThreeLine: true,
            value: c.isActive,
            onChanged: (val) => data.toggleCustomerActive(c.id, val),
          ),
        );
      },
    );
  }

  Widget _buildDriversList(AdminDataProvider data) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showDriverDialog(),
        icon: const Icon(Icons.person_add),
        label: const Text('Add Rider'),
      ),
      body: data.drivers.isEmpty
          ? const Center(child: Text('No delivery riders added yet.'))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
              itemCount: data.drivers.length,
              itemBuilder: (context, index) {
                final d = data.drivers[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: d.isActive
                          ? AdminTheme.successGreen.withValues(alpha: 0.15)
                          : Colors.grey.shade200,
                      child: Icon(
                        Icons.delivery_dining,
                        color: d.isActive ? AdminTheme.successGreen : Colors.grey,
                      ),
                    ),
                    title: Text(d.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(
                      '${d.email}\n${d.phoneNumber} • ${d.isActive ? 'Active' : 'Disabled'} • ${d.isAvailable ? 'Available' : 'Offline'}',
                    ),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.edit_outlined),
                      onPressed: () => _showDriverDialog(driver: d),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
