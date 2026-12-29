import 'package:material_ui/material_ui.dart';

import '../data/gateway.dart';

Future<String?> askReplaySession(BuildContext context) {
  var code = '';
  return showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        title: const Text('Local replay'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enter the temporary code for 127.0.0.1:$localReplayPort. It is used for this request only.',
            ),
            const SizedBox(height: 12),
            TextField(
              autofocus: true,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              maxLength: 32,
              decoration: const InputDecoration(labelText: 'Session code'),
              onChanged: (value) => update(() => code = value),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: validSessionCode(code)
                ? () => Navigator.pop(context, code)
                : null,
            child: const Text('Load replay'),
          ),
        ],
      ),
    ),
  );
}
