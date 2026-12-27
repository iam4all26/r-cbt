import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/api.dart';
import '../core/models.dart';
import '../core/state.dart';
import 'widgets.dart';

/// Set once per device: the school's code (the same one used to sign in to the Recordly app).
class SchoolScreen extends ConsumerStatefulWidget {
  const SchoolScreen({super.key});
  @override
  ConsumerState<SchoolScreen> createState() => _SchoolScreenState();
}

class _SchoolScreenState extends ConsumerState<SchoolScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;
  School? _found;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    final c = _code.text.trim();
    if (c.isEmpty) {
      setState(() => _error = 'Enter the school code.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final s = await ref.read(appProvider.notifier).lookupSchool(c);
      if (!mounted) return;
      setState(() {
        _found = s;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Could not find the school. Check the code and your internet connection.';
        _busy = false;
      });
    }
  }

  Future<void> _use() async {
    setState(() => _busy = true);
    await ref.read(appProvider.notifier).selectSchool(_found!);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final f = _found;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(padding: const EdgeInsets.all(24), shrinkWrap: true, children: [
              Icon(Icons.quiz_outlined, size: 64, color: cs.primary),
              const SizedBox(height: 14),
              Text('R CBT', textAlign: TextAlign.center, style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              if (f == null) ...[
                Text('Enter your school code to begin. This is done once on each device by the school.', textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(height: 24),
                TextField(
                  controller: _code,
                  enabled: !_busy,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.go,
                  onSubmitted: (_) => _find(),
                  decoration: const InputDecoration(labelText: 'School code', prefixIcon: Icon(Icons.school_outlined)),
                ),
                if (_error != null) ...[const SizedBox(height: 12), ErrorBox(_error!)],
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: _busy ? null : _find,
                  icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search),
                  label: const Text('Find school'),
                ),
              ] else ...[
                const SizedBox(height: 18),
                Center(child: SchoolLogo(url: f.logoUrl, size: 96)),
                const SizedBox(height: 14),
                Text(f.name, textAlign: TextAlign.center, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                if (f.expired) ...[const SizedBox(height: 12), const ErrorBox('This school\'s subscription has expired.')],
                const SizedBox(height: 22),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: _busy ? null : _use,
                  child: const Text('Use this school'),
                ),
                TextButton(onPressed: _busy ? null : () => setState(() => _found = null), child: const Text('Not my school')),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
