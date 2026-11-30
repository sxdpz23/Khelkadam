import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/local_game_store.dart';
import 'parent_pin.dart';

class ParentsScreen extends StatefulWidget {
  const ParentsScreen({
    super.key,
    required this.store,
    required this.translate,
  });
  final LocalGameStore store;
  final String Function(String, String, String) translate;

  @override
  State<ParentsScreen> createState() => _ParentsScreenState();
}

class _ParentsScreenState extends State<ParentsScreen> {
  final pin = ParentPin();
  late final AppLifecycleListener lifecycle;
  late Future<bool> configured;
  bool unlocked = false;
  bool busy = false;
  int accessEpoch = 0;
  DialogRoute<String>? pinDialog;

  @override
  void initState() {
    super.initState();
    configured = pin.configured();
    lifecycle = AppLifecycleListener(
      onHide: () {
        setState(() {
          accessEpoch++;
          unlocked = false;
        });
        final route = pinDialog;
        if (route != null && route.isActive)
          route.navigator?.removeRoute(route);
      },
    );
  }

  @override
  void dispose() {
    lifecycle.dispose();
    super.dispose();
  }

  String t(String en, String hi, String mr) => widget.translate(en, hi, mr);

  Future<String?> askPin(String title, {bool confirm = false}) async {
    final key = GlobalKey<FormState>();
    var first = '';
    final route = DialogRoute<String>(
      context: context,
      builder: (dialogContext) {
        Widget field(String label, {bool repeat = false}) => TextFormField(
          decoration: InputDecoration(labelText: label),
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(6),
          ],
          onChanged: repeat ? null : (value) => first = value,
          validator: (value) => value?.length != 6 || (repeat && value != first)
              ? t(
                  'Enter six matching digits',
                  'छह समान अंक दर्ज करें',
                  'जुळणारे सहा अंक टाका',
                )
              : null,
        );
        return AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Form(
            key: key,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                field('PIN'),
                if (confirm)
                  field(
                    t('Confirm PIN', 'PIN की पुष्टि करें', 'PIN पुन्हा टाका'),
                    repeat: true,
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t('Cancel', 'रद्द करें', 'रद्द करा')),
            ),
            FilledButton(
              onPressed: () {
                if (key.currentState!.validate()) {
                  Navigator.pop(dialogContext, first);
                }
              },
              child: Text(t('Continue', 'जारी रखें', 'पुढे जा')),
            ),
          ],
        );
      },
    );
    pinDialog = route;
    try {
      return await Navigator.of(context, rootNavigator: true).push(route);
    } finally {
      if (identical(pinDialog, route)) pinDialog = null;
    }
  }

  Future<void> run(Future<void> Function(int epoch) action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action(accessEpoch);
    } catch (_) {
      message(
        t('Could not access the PIN', 'PIN नहीं खुल सका', 'PIN उघडता आला नाही'),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void message(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  bool stillActive(int epoch) => mounted && accessEpoch == epoch;

  Future<bool> verify(int epoch) async {
    final code = await askPin(
      t('Enter parent PIN', 'अभिभावक PIN दर्ज करें', 'पालक PIN टाका'),
    );
    if (code == null || !stillActive(epoch)) return false;
    final result = await pin.verify(code);
    if (!stillActive(epoch)) return false;
    if (result == PinResult.accepted) return true;
    message(
      result == PinResult.locked
          ? t(
              'Too many attempts. Wait 60 seconds.',
              'बहुत प्रयास हुए। 60 सेकंड रुकें।',
              'खूप प्रयत्न झाले. 60 सेकंद थांबा.',
            )
          : t('Incorrect PIN', 'गलत PIN', 'चुकीचा PIN'),
    );
    return false;
  }

  Future<void> setPin(int epoch, {required bool changing}) async {
    if (changing && !await verify(epoch)) return;
    if (!stillActive(epoch)) return;
    final code = await askPin(
      t('Set a parent PIN', 'अभिभावक PIN बनाएँ', 'पालक PIN तयार करा'),
      confirm: true,
    );
    if (code == null || !stillActive(epoch)) return;
    await pin.setPin(code);
    if (mounted) {
      setState(() {
        configured = Future.value(true);
        unlocked = stillActive(epoch);
      });
    }
  }

  String average(num numerator, int denominator, [String suffix = '']) =>
      denominator == 0
      ? '—'
      : '${(numerator / denominator).toStringAsFixed(1)}$suffix';

  Widget dashboard(bool hasPin) {
    final now = DateTime.now();
    final recent = widget.store.report(now, window: const Duration(hours: 24));
    final all = widget.store.report(now);
    Widget metric(String label, Object value) => ListTile(
      title: Text(label),
      trailing: Text(
        '$value',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
    );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          t('Last 24 hours', 'पिछले 24 घंटे', 'गेल्या 24 तासांत'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        metric(
          t('Levels played', 'खेले गए स्तर', 'खेळलेल्या पातळ्या'),
          recent.levels,
        ),
        metric(t('Stars earned', 'मिले सितारे', 'मिळालेले तारे'), recent.stars),
        metric(
          t('Answer accuracy', 'उत्तर सटीकता', 'उत्तरांची अचूकता'),
          average(recent.correct * 100, recent.answered, '%'),
        ),
        metric(
          t(
            'Active play (seconds)',
            'खेल का समय (सेकंड)',
            'खेळाचा वेळ (सेकंद)',
          ),
          recent.activeTime.inSeconds,
        ),
        metric(t('Play sessions', 'खेल सत्र', 'खेळ सत्रे'), recent.sessions),
        const Divider(),
        Text(
          t('Overall', 'कुल', 'एकूण'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        metric(
          t(
            'New levels completed per session',
            'हर सत्र में पूरे किए गए नए स्तर',
            'प्रति सत्र पूर्ण केलेल्या नवीन पातळ्या',
          ),
          average(all.firstClears, all.sessions),
        ),
        metric(
          t(
            'Active seconds per session',
            'हर सत्र में खेल के सेकंड',
            'प्रति सत्र खेळाचे सेकंद',
          ),
          average(all.activeTime.inMilliseconds / 1000, all.sessions),
        ),
        metric(
          t('Answer accuracy', 'उत्तर सटीकता', 'उत्तरांची अचूकता'),
          average(all.correct * 100, all.answered, '%'),
        ),
        const Divider(),
        SwitchListTile(
          title: Text(t('Level timer', 'स्तर का टाइमर', 'पातळीचा टाइमर')),
          value: widget.store.setting('timer') != 'off',
          onChanged: (enabled) => setState(
            () => widget.store.saveSetting('timer', enabled ? 'on' : 'off'),
          ),
        ),
        if (!hasPin)
          TextButton(
            onPressed: busy
                ? null
                : () => run((epoch) => setPin(epoch, changing: false)),
            child: Text(
              t('Set up lock PIN', 'लॉक PIN बनाएँ', 'लॉक PIN तयार करा'),
            ),
          ),
        if (hasPin) ...[
          TextButton(
            onPressed: busy
                ? null
                : () => run((epoch) => setPin(epoch, changing: true)),
            child: Text(t('Change lock PIN', 'लॉक PIN बदलें', 'लॉक PIN बदला')),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => run((epoch) async {
                    if (!await verify(epoch) || !stillActive(epoch)) return;
                    await pin.remove();
                    if (mounted) {
                      setState(() => configured = Future.value(false));
                    }
                  }),
            child: Text(t('Remove lock', 'लॉक हटाएँ', 'लॉक काढा')),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(t('Parents Analysis', 'अभिभावक रिपोर्ट', 'पालक अहवाल')),
    ),
    body: FutureBuilder<bool>(
      future: configured,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Text(
              t(
                'PIN storage is unavailable',
                'PIN संग्रह उपलब्ध नहीं है',
                'PIN संचयन उपलब्ध नाही',
              ),
            ),
          );
        }
        final hasPin = snapshot.data;
        if (hasPin == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!hasPin || unlocked) return dashboard(hasPin);
        return Center(
          child: FilledButton.icon(
            icon: const Icon(Icons.lock_outline),
            onPressed: busy
                ? null
                : () => run((epoch) async {
                    if (await verify(epoch) && stillActive(epoch)) {
                      setState(() => unlocked = true);
                    }
                  }),
            label: Text(t('Unlock with PIN', 'PIN से खोलें', 'PIN ने उघडा')),
          ),
        );
      },
    ),
  );
}
