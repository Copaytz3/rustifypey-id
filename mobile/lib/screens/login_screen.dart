import 'dart:async';

import 'package:flutter/material.dart';
import 'package:rustify_mobile/models/rustify_models.dart';
import 'package:rustify_mobile/state/rustify_controller.dart';
import 'package:rustify_mobile/widgets/glass_surface.dart';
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
    return RustifyBackdrop(
      mode: widget.controller.themeMode,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: GlassPanel(
                  borderRadius: 26,
                  opacity: 0.1,
                  blur: 28,
                  padding: const EdgeInsets.all(26),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Image.asset(
                          'assets/rustify_logo.png',
                          width: 78,
                          height: 78,
                          errorBuilder: (context, error, stackTrace) => Container(
                            width: 78,
                            height: 78,
                            color: Theme.of(context).colorScheme.primary,
                            alignment: Alignment.center,
                            child: const Text('R', style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold, color: Colors.black)),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'RustifyPey.id',
                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.4),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Liquid Glass Spotify client for Android & iOS',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.68)),
                      ),
                      const SizedBox(height: 26),
                      if (_loginInfo == null)
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: FilledButton.icon(
                            onPressed: _starting ? null : _startLogin,
                            icon: _starting
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.login_rounded),
                            label: const Text('Sign in with Spotify'),
                          ),
                        )
                      else ...[
                        GlassPanel(
                          borderRadius: 18,
                          opacity: 0.08,
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              Text('Enter this code at spotify.com/pair', style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.72))),
                              const SizedBox(height: 10),
                              SelectableText(
                                _loginInfo!.userCode,
                                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold, letterSpacing: 4),
                              ),
                              const SizedBox(height: 14),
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
                      ],
                      if (_statusText != null) ...[
                        const SizedBox(height: 16),
                        Text(_statusText!, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Colors.white.withValues(alpha: 0.72))),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
