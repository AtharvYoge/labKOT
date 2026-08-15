import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/auth/staff_role.dart';
import '../../models/auth/staff_user.dart';
import '../../services/auth/staff_auth_service.dart';
import '../../services/configuration/configuration_service.dart';

/// Studio panel for optional staff roster + PIN bootstrap.
class StaffAccessPanel extends StatefulWidget {
  const StaffAccessPanel({super.key});

  @override
  State<StaffAccessPanel> createState() => _StaffAccessPanelState();
}

class _StaffAccessPanelState extends State<StaffAccessPanel> {
  final _auth = StaffAuthService.instance;
  final _nameController = TextEditingController();
  final _pinController = TextEditingController();
  StaffRole _role = StaffRole.cashier;
  List<StaffUser> _users = [];
  bool _loading = true;
  String? _message;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    try {
      await _auth.ensureBootstrapOwner();
      final users = await _auth.listUsers();
      if (!mounted) return;
      setState(() {
        _users = users;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _message = e.toString();
      });
    }
  }

  Future<void> _addUser() async {
    final name = _nameController.text.trim();
    final pin = _pinController.text.trim();
    if (name.isEmpty || pin.length < 4) {
      setState(() => _message = 'Name and 4+ digit PIN required');
      return;
    }
    try {
      await _auth.createUser(displayName: name, role: _role, pin: pin);
      _nameController.clear();
      _pinController.clear();
      setState(() => _message = 'Staff user added');
      await _reload();
    } catch (e) {
      setState(() => _message = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled =
        ConfigurationService.instance.features.isEnabled('staffAuth');

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          'Staff Access',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          enabled
              ? 'Staff Auth is ON. PIN sessions are stored locally on this '
                  'master — no cloud required.'
              : 'Staff Auth is OFF. Enable it under Features to require PIN '
                  'sign-in. Local restaurant workflows stay open until then.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        if (!enabled)
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Optional authentication'),
              subtitle: Text(
                'Turn on Features → Staff Auth (PIN), then manage the roster '
                'here. Default owner PIN after bootstrap: 1234',
              ),
            ),
          ),
        if (enabled) ...[
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            Text(
              'Roster',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            for (final user in _users)
              Card(
                child: ListTile(
                  title: Text(user.displayName),
                  subtitle: Text(
                    '${user.role.label}'
                    '${user.isActive ? '' : ' · inactive'}',
                  ),
                  trailing: Switch(
                    value: user.isActive,
                    onChanged: user.role == StaffRole.owner
                        ? null
                        : (v) async {
                            await _auth.setUserActive(user.userId, v);
                            await _reload();
                          },
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              'Add staff',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Display name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _pinController,
              obscureText: true,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(8),
              ],
              decoration: const InputDecoration(
                labelText: 'PIN',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<StaffRole>(
              // ignore: deprecated_member_use
              value: _role,
              decoration: const InputDecoration(
                labelText: 'Role',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final role in StaffRole.values)
                  DropdownMenuItem(value: role, child: Text(role.label)),
              ],
              onChanged: (role) {
                if (role != null) setState(() => _role = role);
              },
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _addUser,
              child: const Text('Add user'),
            ),
          ],
        ],
        if (_message != null) ...[
          const SizedBox(height: 12),
          Text(_message!),
        ],
      ],
    );
  }
}
