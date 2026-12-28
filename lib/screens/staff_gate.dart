import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../cbt_exam/cbt_activity_screen.dart';
import '../cbt_exam/cbt_offline_ui.dart';
import '../core/api.dart';
import '../core/state.dart';
import 'cbt_images_screen.dart';
import 'cbt_screens.dart';
import 'station.dart';
import 'widgets.dart';

/// The staff side (admin and ICT officer). Students never see this: it opens from the small icon on the exam page.
class StaffGate extends ConsumerWidget {
  const StaffGate({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signedIn = ref.watch(appProvider.select((s) => s.profile != null));
    return signedIn ? const StaffHome() : const StaffLoginScreen();
  }
}

class StaffLoginScreen extends ConsumerStatefulWidget {
  const StaffLoginScreen({super.key});
  @override
  ConsumerState<StaffLoginScreen> createState() => _StaffLoginState();
}

class _StaffLoginState extends ConsumerState<StaffLoginScreen> {
  final _id = TextEditingController();
  final _pw = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  bool _numeric = false;
  String? _error;

  @override
  void dispose() {
    _id.dispose();
    _pw.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_id.text.trim().isEmpty || _pw.text.isEmpty) {
      setState(() => _error = 'Enter your login ID and password.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(appProvider.notifier).login(_id.text, _pw.text);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Could not sign in. Try again.';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final app = ref.watch(appProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Staff sign in')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(padding: const EdgeInsets.all(24), shrinkWrap: true, children: [
              Center(child: SchoolLogo(url: app.school?.logoUrl, size: 72)),
              const SizedBox(height: 12),
              Text(app.school?.name ?? '', textAlign: TextAlign.center, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('For the admin and the ICT officer.', textAlign: TextAlign.center, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: 22),
              if (app.notice != null) ...[ErrorBox(app.notice!), const SizedBox(height: 12)],
              TextField(
                controller: _id,
                enabled: !_busy,
                autocorrect: false,
                enableSuggestions: false,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Login ID', prefixIcon: Icon(Icons.person_outline)),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _pw,
                enabled: !_busy,
                obscureText: _hide,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: _numeric ? TextInputType.number : TextInputType.visiblePassword,
                inputFormatters: _numeric ? [FilteringTextInputFormatter.digitsOnly] : null,
                textInputAction: TextInputAction.go,
                onSubmitted: (_) => _login(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                    TextButton(
                      onPressed: () => setState(() => _numeric = !_numeric),
                      child: Text(_numeric ? 'ABC' : '123'),
                    ),
                    IconButton(
                      tooltip: _hide ? 'Show' : 'Hide',
                      icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ]),
                ),
              ),
              if (_error != null) ...[const SizedBox(height: 12), ErrorBox(_error!)],
              const SizedBox(height: 18),
              FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: _busy ? null : _login,
                icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login),
                label: const Text('Sign in'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class StaffHome extends ConsumerWidget {
  const StaffHome({super.key});

  Widget _card(BuildContext context, IconData icon, String title, String sub, Widget Function() screen) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: CircleAvatar(backgroundColor: cs.primaryContainer, child: Icon(icon, color: cs.primary)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(sub),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen())),
      ),
    );
  }

  Future<void> _changeSchool(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Change school?'),
        content: const Text('This device will ask for a school code again. Exams saved on this device for this school are kept.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Change school')),
        ],
      ),
    );
    if (ok != true) return;
    final nav = Navigator.of(context);
    await ref.read(appProvider.notifier).changeSchool();
    nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final app = ref.watch(appProvider);
    final p = app.profile;
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('CBT staff'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(appProvider.notifier).logout(),
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(p?.name ?? '', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        Text('${p?.roleLabel ?? ''}  |  ${app.school?.name ?? ''}', style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
        const SizedBox(height: 18),
        _card(context, Icons.computer, 'CBT exams', 'Create exams, add questions, rules, monitor and offline packs', () => const CbtExamsScreen()),
        _card(context, Icons.event, 'CBT schedule', 'Exam dates, times and availability', () => const CbtScheduleScreen()),
        _card(context, Icons.image_outlined, 'Question pictures', 'Upload graphs and diagrams for questions and options', () => const CbtImagesScreen()),
        _card(context, Icons.history, 'CBT activity', 'Who did what in CBT, and when', () => const CbtActivityScreen()),
        if (ref.watch(stationProvider).valueOrNull != null)
          Card(
            margin: const EdgeInsets.only(bottom: 10),
            color: cs.primaryContainer,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              leading: Icon(Icons.play_circle_outline, color: cs.primary),
              title: Text('Offline exam running: ${ref.watch(stationProvider).valueOrNull!.title}', style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text('Students on this device see only the registration number box.'),
              trailing: FilledButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: const Text('End the offline exam on this device?'),
                      content: const Text('The device goes back to the normal online exam form. Finished exams stay on the device and are sent when it is online.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('End')),
                      ],
                    ),
                  );
                  if (ok == true) await ref.read(stationProvider.notifier).end();
                },
                child: const Text('End'),
              ),
            ),
          ),
        if (ref.watch(stationProvider).valueOrNull != null)
          _card(context, Icons.swap_horiz, 'Switch exam', 'Run a different saved exam on this device', () => const StationSetupScreen())
        else
          _card(context, Icons.play_circle_outline, 'Start offline exam', 'Turn this device into an exam station for a saved exam', () => const StationSetupScreen()),
        _card(context, Icons.offline_pin_outlined, 'Offline exams on this device', 'Saved exams and finished exams waiting to be sent', () => const CbtDeviceOfflineScreen()),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => _changeSchool(context, ref),
          icon: const Icon(Icons.swap_horiz),
          label: const Text('Change school'),
        ),
      ]),
    );
  }
}
