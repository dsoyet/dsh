import 'package:material_ui/material_ui.dart';

import '../settings/settings.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage(this.settings, {super.key});
  final Settings settings;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final fields = [
    widget.settings.key,
    widget.settings.url,
    widget.settings.model,
  ].map((s) => TextEditingController(text: s)).toList();
  final form = GlobalKey<FormState>();
  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final value = Settings(
      key: fields[0].text.trim(),
      url: fields[1].text.trim().replaceFirst(RegExp(r'/+$'), ''),
      model: fields[2].text.trim(),
    );
    try {
      await value.save();
      if (mounted) Navigator.pop(context, value);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save settings')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Settings'),
      actions: [TextButton(onPressed: save, child: const Text('Save'))],
    ),
    body: Form(
      key: form,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          for (final (i, label) in ['API key', 'Base URL', 'Model'].indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: TextFormField(
                controller: fields[i],
                obscureText: i == 0,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: label,
                  filled: true,
                  border: const OutlineInputBorder(),
                ),
                validator: (s) {
                  if (s == null || s.trim().isEmpty) return 'Required';
                  if (i == 1) {
                    final uri = Uri.tryParse(s.trim());
                    if (uri == null ||
                        uri.host.isEmpty ||
                        !['https', 'http'].contains(uri.scheme)) {
                      return 'Enter a valid base URL';
                    }
                  }
                  return null;
                },
              ),
            ),
        ],
      ),
    ),
  );
}
