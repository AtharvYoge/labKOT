import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/auth/auth_session_service.dart';
import '../../services/auth/staff_auth_service.dart';
import '../../services/configuration/configuration_service.dart';
import '../../services/network/remote_network_backend.dart';
import '../../services/network/server_config.dart';

/// Wraps an app shell with optional PIN login when `staffAuth` is enabled.
///
/// When the flag is off, [child] is shown immediately (offline-first parity).
class StaffAuthGate extends StatefulWidget {
  const StaffAuthGate({
    super.key,
    required this.child,
    required this.appFlavor,
    this.localLogin = true,
    this.title = 'Staff Sign In',
  });

  final Widget child;
  final String appFlavor;

  /// Master / local SQLite login when true; LAN HTTP login when false.
  final bool localLogin;
  final String title;

  @override
  State<StaffAuthGate> createState() => _StaffAuthGateState();
}

class _StaffAuthGateState extends State<StaffAuthGate> {
  final _pinController = TextEditingController();
  final _auth = AuthSessionService.instance;
  final _config = ConfigurationService.instance;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onChanged);
    _config.addListener(_onChanged);
  }

  @override
  void dispose() {
    _auth.removeListener(_onChanged);
    _config.removeListener(_onChanged);
    _pinController.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _submit() async {
    final pin = _pinController.text.trim();
    if (pin.length < 4) {
      setState(() => _error = 'Enter a 4+ digit PIN');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (widget.localLogin) {
        await StaffAuthService.instance.ensureBootstrapOwner();
        await StaffAuthService.instance.loginWithPin(
          pin: pin,
          appFlavor: widget.appFlavor,
          deviceLabel: widget.appFlavor,
        );
      } else {
        if (!ServerConfig.isClientEndpointReady) {
          setState(() {
            _error = 'Connect to Counter first, then sign in.';
            _submitting = false;
          });
          return;
        }
        final remote = RemoteNetworkBackend();
        await remote.loginWithPin(
          pin: pin,
          appFlavor: widget.appFlavor,
          deviceLabel: widget.appFlavor,
        );
      }
      _pinController.clear();
    } catch (e) {
      setState(() => _error = 'Sign in failed. Check PIN and try again.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_auth, _config]),
      builder: (context, _) {
        if (!_auth.needsLogin) return widget.child;

        return Scaffold(
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Card(
                margin: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.title,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Staff Auth is on. Enter your PIN to continue.\n'
                        'Works offline on this restaurant LAN.',
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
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
                        onSubmitted: (_) => _submit(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _submitting ? null : _submit,
                        child: _submitting
                            ? const SizedBox(
                                height: 18,
                                width: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Sign In'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
