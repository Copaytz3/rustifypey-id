import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rustify_mobile/models/rustify_models.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:url_launcher/url_launcher.dart';

class LoginScreen extends StatefulWidget {
  final RustifyController controller;

  const LoginScreen({super.key, required this.controller});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  DeviceLoginInfo? _loginInfo;
  bool _starting = false;
  String? _statusText;
  Timer? _pollTimer;

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _startLogin() async {
    setState(() {
      _starting = true;
      _statusText = null;
    });
    final info = await widget.controller.startDeviceLogin();
    if (!mounted) return;
    setState(() {
      _starting = false;
      _loginInfo = info;
      _statusText = info == null ? widget.controller.lastError : 'Waiting for approval on Spotify...';
    });
    if (info != null) {
      _pollTimer?.cancel();
      _pollTimer = Timer.periodic(
        Duration(seconds: info.intervalSecs.clamp(3, 15)),
        (_) => _poll(info.deviceCode),
      );
    }
  }

  Future<void> _poll(String deviceCode) async {
    final status = await widget.controller.pollDeviceLogin(deviceCode);
    if (!mounted) return;
    if (status == 'approved') {
      _pollTimer?.cancel();
    } else if (status == 'expired' || status == 'denied') {
      _pollTimer?.cancel();
      setState(() {
        _statusText = 'Login $status. Please try again.';
        _loginInfo = null;
      });
    }
  }

  Future<void> _openBrowser() async {
    final info = _loginInfo;
    if (info == null) return;
    final raw = info.verificationUriComplete ?? info.verificationUri;
    final uri = Uri.tryParse(raw);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'R',
                      style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: Colors.black),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text('RustifyPey.id', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text(
                    'Native Rust Spotify engine for Android & iOS',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                  ),
                  const SizedBox(height: 28),
                  if (_loginInfo == null)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _starting ? null : _startLogin,
                        icon: _starting
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.login),
                        label: const Text('Sign in with Spotify'),
                      ),
                    )
                  else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            const Text('Enter this code at spotify.com/pair', style: TextStyle(color: Colors.white70)),
                            const SizedBox(height: 12),
                            SelectableText(
                              _loginInfo!.userCode,
                              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: 4),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: _openBrowser,
                                icon: const Icon(Icons.open_in_new),
                                label: const Text('Open Spotify Pair'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (_statusText != null) ...[
                    const SizedBox(height: 16),
                    Text(_statusText!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
