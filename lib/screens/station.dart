import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../cbt_exam/cbt_entry_screen.dart';
import '../cbt_exam/cbt_offline_core.dart';
import '../cbt_exam/cbt_offline_ui.dart';
import '../core/state.dart';
import 'widgets.dart';

/// An offline exam station: this device runs one saved exam for students with only a registration number box.
/// Set up and ended by staff. It survives an app restart until staff end it.
class Station {
  final Map<String, dynamic> pack;
  const Station(this.pack);
  int get examId => ((pack['exam'] as Map)['exam_id'] as num).toInt();
  String get title => '${(pack['exam'] as Map)['title']}';
  String get cls => '${(pack['exam'] as Map)['class']}';
}

const _kStationExam = 'station_exam_v1';
const _kStationCode = 'station_code_v1';

final stationProvider = AsyncNotifierProvider<StationController, Station?>(StationController.new);

class StationController extends AsyncNotifier<Station?> {
  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  String get _base => ref.read(appProvider).school?.apiBase ?? '';

  @override
  Future<Station?> build() async {
    final prefs = ref.read(prefsProvider);
    final id = prefs.getInt(_kStationExam);
    if (id == null || _base.isEmpty) return null;
    try {
      final pack = await CbtOfflineStore.instance.loadPack(_base, id);
      final code = await _secure.read(key: _kStationCode);
      if (pack == null || code == null) throw 'gone';
      final secure = await cbtUnlockPack(Map<String, dynamic>.from(pack['secure'] as Map), code);
      if (secure == null) throw 'bad';
      CbtUnlocked.put(id, '${pack['pack_version']}', code, secure);
      return Station(pack);
    } catch (_) {
      await _forget();
      return null;
    }
  }

  Future<void> _forget() async {
    await ref.read(prefsProvider).remove(_kStationExam);
    try {
      await _secure.delete(key: _kStationCode);
    } catch (_) {}
  }

  /// Returns an error text, or null when the station is on.
  Future<String?> start(Map<String, dynamic> pack, String code) async {
    final secure = await cbtUnlockPack(Map<String, dynamic>.from(pack['secure'] as Map), code.trim());
    if (secure == null) return 'Wrong exam code, or the saved exam is damaged.';
    final s = Station(pack);
    CbtUnlocked.put(s.examId, '${pack['pack_version']}', code.trim(), secure);
    await ref.read(prefsProvider).setInt(_kStationExam, s.examId);
    try {
      await _secure.write(key: _kStationCode, value: code.trim());
    } catch (_) {}
    state = AsyncData(s);
    return null;
  }

  Future<void> end() async {
    await _forget();
    state = const AsyncData(null);
  }
}

/// What the app shows to students: the offline station page when staff turned a station on, otherwise the online form.
class StudentRoot extends ConsumerWidget {
  const StudentRoot({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = ref.watch(stationProvider);
    return st.when(
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (_, __) => const CbtEntryScreen(),
      data: (s) => s == null ? const CbtEntryScreen() : CbtOfflineStartScreen(key: ValueKey('st${s.examId}'), pack: s.pack),
    );
  }
}

/// Staff: choose a saved exam, enter its code, and turn this device into the station.
class StationSetupScreen extends ConsumerStatefulWidget {
  const StationSetupScreen({super.key});
  @override
  ConsumerState<StationSetupScreen> createState() => _StationSetupState();
}

class _StationSetupState extends ConsumerState<StationSetupScreen> {
  List<Map<String, dynamic>>? _packs;
  final _code = TextEditingController();
  Map<String, dynamic>? _pick;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final base = ref.read(appProvider).school?.apiBase ?? '';
    CbtOfflineStore.instance.listPacks(base).then((p) {
      if (mounted) setState(() => _packs = p);
    });
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    if (_code.text.trim().isEmpty) {
      setState(() => _error = 'Enter the exam code.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final nav = Navigator.of(context);
    final err = await ref.read(stationProvider.notifier).start(_pick!, _code.text);
    if (!mounted) return;
    if (err != null) {
      setState(() {
        _busy = false;
        _error = err;
      });
      return;
    }
    nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    final packs = _packs;
    return Scaffold(
      appBar: AppBar(title: const Text('Start offline exam')),
      body: packs == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(padding: const EdgeInsets.all(16), children: [
              if (packs.isEmpty)
                Text('No exam is saved on this device. Open CBT exams, then tap Offline on a scheduled exam to download it first.', style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant))
              else if (_pick == null) ...[
                Text('Choose the exam this device will run.', style: t.bodyMedium),
                const SizedBox(height: 10),
                for (final p in packs)
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(Icons.offline_pin_outlined, color: cs.primary),
                      title: Text('${(p['exam'] as Map)['title']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${(p['exam'] as Map)['class']}  |  ${(p['exam'] as Map)['student_count']} students'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => setState(() => _pick = p),
                    ),
                  ),
              ] else ...[
                Text('${(_pick!['exam'] as Map)['title']}', style: t.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                Text('${(_pick!['exam'] as Map)['class']}', style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(height: 16),
                TextField(
                  controller: _code,
                  enabled: !_busy,
                  keyboardType: TextInputType.number,
                  maxLength: 12,
                  onSubmitted: (_) => _go(),
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Exam code', prefixIcon: Icon(Icons.key_outlined), counterText: ''),
                ),
                if (_error != null) ...[const SizedBox(height: 12), ErrorBox(_error!)],
                const SizedBox(height: 16),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: _busy ? null : _go,
                  icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.play_arrow),
                  label: const Text('Start for students'),
                ),
                TextButton(onPressed: _busy ? null : () => setState(() => _pick = null), child: const Text('Choose another exam')),
              ],
            ]),
    );
  }
}
