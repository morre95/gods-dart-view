import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import '../data/gateway.dart';
import '../data/provider_settings.dart';
import 'events.dart';

class Providers extends StatefulWidget {
  const Providers(this.settings, {required this.sample, super.key});

  final ProviderSettings settings;
  final bool sample;

  @override
  State<Providers> createState() => _ProvidersState();
}

class _ProvidersState extends State<Providers> with WidgetsBindingObserver {
  final _address = TextEditingController();
  final _code = TextEditingController();
  ServiceMode? _mode;
  bool _testing = false;
  bool _tested = false;
  String? _error;
  Timer? _cooldown;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_testing &&
        (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused)) {
      _edit();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cooldown?.cancel();
    _address.dispose();
    _code.dispose();
    super.dispose();
  }

  void _edit({bool destinationChanged = false}) {
    widget.settings.discardTest();
    _cooldown?.cancel();
    _cooldown = null;
    if (destinationChanged) _code.clear();
    setState(() {
      _tested = _testing = false;
      _error = null;
    });
  }

  void _select(ServiceMode mode) {
    if (mode == _mode) return;
    _mode = mode;
    _address.clear();
    _edit(destinationChanged: true);
  }

  Future<void> _test(Destination destination) async {
    FocusScope.of(context).unfocus();
    setState(() {
      _testing = true;
      _error = null;
    });
    try {
      final success = await widget.settings.testConnection(
        destination,
        _code.text,
      );
      if (!mounted || !success) return;
      setState(() {
        _tested = true;
        _testing = false;
      });
    } on Exception catch (error) {
      if (!mounted) return;
      setState(() {
        _testing = false;
        _error = switch (error) {
          ServiceRefused(status: 401) =>
            'Session expired or invalid. Check your code.',
          ServiceRefused(status: 403) =>
            'This session cannot access the replay.',
          SessionConflict() => 'Enter a different code for this service.',
          FormatException() =>
            'Incompatible reply. This app needs a complete v1 replay.',
          _ => 'Connection failed. Check the address and service.',
        };
        if (error case ServiceRefused(
          status: 429,
          retrySeconds: final seconds?,
        )) {
          _error = null;
          _cooldown = Timer(
            Duration(seconds: seconds),
            () => setState(() => _cooldown = null),
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.settings.active;
    final heading = Theme.of(context).textTheme.titleLarge;
    return Scaffold(
      appBar: AppBar(title: const FittedBox(child: Text('Data providers'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Flight replay', style: heading),
                  const SizedBox(height: 8),
                  const Text(
                    'GDV 01 · Free offline sample. No data sent.',
                    style: TextStyle(color: secondary),
                  ),
                  const SizedBox(height: 16),
                  if (active != null) ...[
                    Text(
                      active.mode == ServiceMode.shared
                          ? 'Shared service connected'
                          : 'Self-hosted service connected',
                      style: const TextStyle(color: mint),
                    ),
                    Text(active.origin.toString()),
                    if (_mode == null) _terms(active.mode),
                    Wrap(
                      spacing: 12,
                      children: [
                        if (_mode == null)
                          OutlinedButton(
                            onPressed: () {
                              _select(active.mode);
                              _address.text = active.origin.toString();
                            },
                            child: const Text('Change service'),
                          ),
                        TextButton(
                          onPressed: () {
                            widget.settings.disconnect();
                            _code.clear();
                            Navigator.pop(context);
                          },
                          child: const Text(
                            'Disconnect',
                            style: TextStyle(color: amber),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (active == null || _mode != null) ...[
                    Text(
                      active == null
                          ? 'Connect a service for GDV 02'
                          : 'Replace the connection',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 10,
                      children: [
                        for (final mode in ServiceMode.values)
                          ChoiceChip(
                            label: Text(
                              mode == ServiceMode.selfHosted
                                  ? 'Self-hosted'
                                  : 'Shared service',
                            ),
                            selected: _mode == mode,
                            onSelected: (_) => _select(mode),
                          ),
                      ],
                    ),
                    if (_mode case final mode?) ..._form(mode),
                  ],
                  const Divider(height: 36),
                  Text('Earthquakes', style: heading),
                  const SizedBox(height: 8),
                  Text(
                    widget.sample
                        ? 'Offline · Simulated locations'
                        : 'Direct · USGS',
                    style: const TextStyle(color: mint),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'The US Geological Survey offers worldwide reports from the past day for free. '
                    'When enabled, the app requests the full feed from earthquake.usgs.gov about once a minute. '
                    'USGS sees your IP address. No setup required.',
                    style: TextStyle(color: secondary),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, !widget.sample),
                    child: Text(
                      widget.sample ? 'Use USGS data' : 'Use sample data',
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

  Widget _terms(ServiceMode mode) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(
      'GDV 02 · Simulated North Pacific flight, 40–60° N and 160° E to 160° W. '
      'Each test or play shares your IP address, session code and these bounds. '
      'The code stays in memory only.\n\n'
      'Live aircraft · Off until you switch them on, and only if the operator offers them. '
      'The app then asks for a report about every 15 seconds and sends only the session code.\n\n'
      '${mode == ServiceMode.selfHosted ? 'You run the service. The sample is free. Hosting costs may apply.' : 'The operator sets fees and quotas. Confirm their identity, privacy terms and charges before testing.'}',
      style: const TextStyle(color: secondary, height: 1.4),
    ),
  );

  List<Widget> _form(ServiceMode mode) {
    final destination = Destination.tryParse(
      mode,
      _address.text,
      allowLoopback: kDebugMode,
    );
    final local = kDebugMode && mode == ServiceMode.selfHosted;
    final valid = destination != null && validSessionCode(_code.text);
    return [
      _terms(mode),
      Text(
        mode == ServiceMode.shared
            ? 'Ask your operator for the HTTPS address and a temporary session code.'
            : 'Start the v1 replay service and enter its HTTPS address and temporary session code.',
      ),
      if (local)
        const Text(
          'USB debug sample · http://127.0.0.1:8787 or your forwarded port',
          style: TextStyle(color: secondary),
        ),
      const SizedBox(height: 14),
      TextField(
        controller: _address,
        keyboardType: TextInputType.url,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          labelText: 'Service address',
          hintText: 'https://replay.example',
          errorMaxLines: 3,
          errorText: _address.text.isNotEmpty && destination == null
              ? 'Use an HTTPS host and optional port only.'
              : null,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => _edit(destinationChanged: true),
      ),
      if (destination != null) ...[
        const SizedBox(height: 10),
        Text(
          'Send to ${destination.origin}',
          style: const TextStyle(color: mint),
        ),
        if (mode == ServiceMode.shared)
          Text('Operator host · ${destination.origin.host}'),
      ],
      const SizedBox(height: 14),
      TextField(
        key: ValueKey((mode, _address.text)),
        controller: _code,
        enabled: destination != null,
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        enableIMEPersonalizedLearning: false,
        decoration: InputDecoration(
          labelText: 'Session code',
          helperText:
              '32 lowercase hex characters. Never enter a provider key.',
          helperMaxLines: 4,
          errorText: _code.text.isNotEmpty && !validSessionCode(_code.text)
              ? 'Use 32 characters from 0–9 and a–f.'
              : null,
          errorMaxLines: 3,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) => _edit(),
      ),
      const SizedBox(height: 12),
      if (_tested || _error != null || _cooldown != null)
        Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _tested
                  ? 'Compatible · GDV 02 simulated replay · v1'
                  : _error ?? 'Rate limited · Please wait',
              style: TextStyle(color: _tested ? mint : amber),
            ),
          ),
        ),
      if (_tested)
        FilledButton(
          onPressed: () {
            widget.settings.enable();
            _code.clear();
            Navigator.pop(context);
          },
          child: const Text('Enable service'),
        )
      else
        FilledButton(
          onPressed: valid && !_testing && _cooldown == null
              ? () => _test(destination)
              : null,
          child: Text(_testing ? 'Testing…' : 'Test connection'),
        ),
    ];
  }
}
