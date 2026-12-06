import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/customer_models.dart';
import '../providers/customer_data_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/customer_widgets.dart';

class AddressesScreen extends StatelessWidget {
  const AddressesScreen({super.key});

  Future<void> _showAddressDialog(BuildContext context, {CustomerAddress? address}) async {
    final nameCtrl = TextEditingController(text: address?.recipientName ?? '');
    final phoneCtrl = TextEditingController(text: address?.contactNumber ?? '');
    final streetCtrl = TextEditingController(text: address?.streetAddress ?? '');
    final cityCtrl = TextEditingController(text: address?.city ?? 'Colombo');
    final noteCtrl = TextEditingController(text: address?.deliveryInstructions ?? '');
    bool isDefault = address?.isDefault ?? true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(address == null ? 'Add Delivery Address' : 'Edit Delivery Address'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Recipient Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  decoration: const InputDecoration(labelText: 'Contact Number'),
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: streetCtrl,
                  decoration: const InputDecoration(labelText: 'Street Address'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: cityCtrl,
                  decoration: const InputDecoration(labelText: 'City'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Delivery Instructions (optional)'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Set as default address'),
                  value: isDefault,
                  onChanged: (v) => setDialogState(() => isDefault = v ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final data = context.read<CustomerDataProvider>();
                final ok = await data.saveAddress(
                  id: address?.id,
                  body: {
                    'recipient_name': nameCtrl.text.trim(),
                    'contact_number': phoneCtrl.text.trim(),
                    'street_address': streetCtrl.text.trim(),
                    'city': cityCtrl.text.trim(),
                    'delivery_instructions': noteCtrl.text.trim(),
                    'is_default': isDefault,
                  },
                );
                if (!ctx.mounted) return;
                if (ok) {
                  Navigator.pop(ctx);
                } else if (data.error != null) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(data.error!), backgroundColor: CustomerTheme.errorRed),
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
    final data = context.watch<CustomerDataProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Saved Addresses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showAddressDialog(context),
        icon: const Icon(Icons.add_location_alt_outlined),
        label: const Text('Add Address'),
      ),
      body: data.addresses.isEmpty
          ? const EmptyStateWidget(
              icon: Icons.location_off_outlined,
              title: 'No saved addresses',
              subtitle: 'Add a delivery address so you can place orders quickly.',
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
              itemCount: data.addresses.length,
              itemBuilder: (context, index) {
                final a = data.addresses[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: ListTile(
                    leading: Icon(
                      a.isDefault ? Icons.home : Icons.location_on_outlined,
                      color: CustomerTheme.primaryOrange,
                    ),
                    title: Text(
                      '${a.recipientName}${a.isDefault ? ' (Default)' : ''}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text('${a.formatted}\n${a.contactNumber}'),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _showAddressDialog(context, address: a),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline, color: CustomerTheme.errorRed),
                          onPressed: () => data.deleteAddress(a.id),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}
