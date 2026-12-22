import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/assistant_client.dart';
import '../../domain/assistant_context.dart';
import '../../domain/assistant_models.dart';
import '../../domain/assistant_safety.dart';
import '../../domain/daily_log.dart';
import '../../domain/setting_keys.dart';
import '../../services/secure_vault.dart';
import '../components/basics.dart';
import '../components/icons.dart';
import '../theme.dart';

typedef _Provider = ({
  String name,
  String icon,
  String detail,
  String keyName,
  String keyPrefix,
  String keyLabel,
  String keyHint,
  String wrongKey,
  String missingKey,
  String missingForMessage,
  String removed,
});

const Map<String, _Provider> _providers = {
  'anthropic': (
    name: 'Anthropic',
    icon: '✳\uFE0E',
    detail: 'API key or Claude CLI login',
    keyName: SecureSecretKeys.anthropicApiKey,
    keyPrefix: 'sk-ant-',
    keyLabel: 'Anthropic API key or CLI token',
    keyHint: 'sk-ant-api… or sk-ant-oat…',
    wrongKey: 'Anthropic credentials start with sk-ant- (an API key or a `claude setup-token` token).',
    missingKey:
        'Add an Anthropic API key, or paste a token from `claude setup-token`.',
    missingForMessage:
        'Add an Anthropic key or CLI token before sending a message.',
    removed: 'Anthropic credential removed from this device. Revoke it in the Anthropic console to invalidate it everywhere.',
  ),
  'openai': (
    name: 'OpenAI',
    icon: '✦',
    detail: 'Cloud · your key',
    keyName: SecureSecretKeys.openAiApiKey,
    keyPrefix: 'sk-',
    keyLabel: 'OpenAI project API key',
    keyHint: 'sk-proj-…',
    wrongKey: 'That does not look like an OpenAI API key.',
    missingKey: 'Add an OpenAI project key, or choose another provider.',
    missingForMessage: 'Add an OpenAI key before sending a message.',
    removed: 'OpenAI key removed.',
  ),
  'openrouter': (
    name: 'OpenRouter',
    icon: '⟡',
    detail: 'Many models · your key',
    keyName: SecureSecretKeys.openRouterApiKey,
    keyPrefix: 'sk-or-',
    keyLabel: 'OpenRouter API key',
    keyHint: 'sk-or-v1-…',
    wrongKey:
        'That does not look like an OpenRouter API key (expected sk-or-…).',
    missingKey: 'Add an OpenRouter API key, or choose another provider.',
    missingForMessage: 'Add an OpenRouter key before sending a message.',
    removed: 'OpenRouter key removed.',
  ),
};

const _categories = [
  (
    key: 'cycle',
    title: 'Cycle summary',
    detail: 'Period starts and current prediction',
  ),
  (
    key: 'symptoms',
    title: 'Symptoms & mood',
    detail: 'Up to 30 recent logged days',
  ),
  (
    key: 'fertility',
    title: 'Fertility & intimacy',
    detail: 'BBT, tests, discharge, sex, and pregnancy timing · Sensitive',
  ),
  (
    key: 'notes',
    title: 'Private notes',
    detail: 'Up to 12 recent notes · Sensitive',
  ),
];

const _starters = [
  'What can change cycle length?',
  'Help me prepare questions for my doctor.',
  'Explain my fertile-window estimate.',
];

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});
  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _keyInput = TextEditingController();
  final _modelInput = TextEditingController();
  final _message = TextEditingController();
  final _scroll = ScrollController();

  String _provider = 'anthropic';
  String _model = defaultAnthropicModel;
  String? _key;
  AssistantConsent _consent = AssistantConsent.none;
  String _vaultLabel = 'secure storage';
  List<ChatMessage> _messages = const [];
  bool _loading = true;
  bool _busy = false;
  bool _setupOpen = false;
  bool _contextOpen = false;
  String? _error;
  String? _notice;

  SecureVault get _vault => ref.read(vaultProvider);
  _Provider get _info => _providers[_provider]!;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _keyInput.dispose();
    _modelInput.dispose();
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final store = ref.read(storeProvider);
      final settings = await store.settings();
      final saved = settings[SK.aiProvider];
      final provider = _providers.containsKey(saved) ? saved! : 'anthropic';
      // Early versions kept the OpenAI key in the database.
      if (settings[SK.aiKey] case final legacy? when legacy.isNotEmpty) {
        await _vault.write(SecureSecretKeys.openAiApiKey, legacy);
        await store.removeSetting(SK.aiKey);
      }
      final key = await _vault.read(_providers[provider]!.keyName);
      final status = await _vault.status();
      if (!mounted) return;
      final model = settings[SK.aiModel] ?? '';
      setState(() {
        _provider = provider;
        _useModel(model.isEmpty ? defaultModelFor(provider) : model);
        _consent = parseAssistantConsent(settings[SK.aiConsent]);
        _key = _orNull(key);
        _vaultLabel = status.persistence == 'memory'
            ? 'memory only until the app closes'
            : '${status.persistence}${status.hardwareBacked ? ' · hardware protected' : ''}';
        _setupOpen = _key == null;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load AI settings.';
        _loading = false;
        _setupOpen = true;
      });
    }
  }

  static String? _orNull(String? text) =>
      text == null || text.isEmpty ? null : text;

  /// A saved model that is no longer offered falls back to the default.
  void _useModel(String model) {
    final offered = switch (_provider) {
      'anthropic' => anthropicModels,
      'openrouter' => openRouterFreeModels,
      _ => null,
    };
    _model = offered == null || offered.any((item) => item.id == model)
        ? model
        : defaultModelFor(_provider);
    _modelInput.text = _model;
  }

  Future<void> _choose(String provider) async {
    final key = await _vault.read(_providers[provider]!.keyName);
    if (!mounted) return;
    setState(() {
      _provider = provider;
      _useModel(defaultModelFor(provider));
      _error = null;
      _notice = null;
      _key = _orNull(key);
      _keyInput.clear();
    });
  }

  Future<void> _save() async {
    setState(() {
      _error = null;
      _notice = null;
    });
    try {
      final supplied = _keyInput.text.trim();
      if (supplied.isNotEmpty) {
        if (!supplied.startsWith(_info.keyPrefix)) {
          setState(() => _error = _info.wrongKey);
          return;
        }
        await _vault.write(_info.keyName, supplied);
      }
      final model = _model.trim().isEmpty
          ? defaultModelFor(_provider)
          : _model.trim();
      final store = ref.read(storeProvider);
      await store.setSetting(SK.aiProvider, _provider);
      await store.setSetting(SK.aiModel, model);
      if (!mounted) return;
      setState(() {
        _useModel(model);
        if (supplied.isNotEmpty) {
          _key = supplied;
          _keyInput.clear();
        }
        if (_key == null) {
          _error = _info.missingKey;
        } else {
          _setupOpen = false;
          _notice = 'AI connection settings saved.';
        }
      });
    } on Object {
      if (mounted) setState(() => _error = 'Could not save AI settings.');
    }
  }

  Future<void> _removeKey() async {
    try {
      await _vault.delete(_info.keyName);
      if (!mounted) return;
      setState(() {
        _key = null;
        _keyInput.clear();
        _error = null;
        _notice = _info.removed;
      });
    } on Object {
      if (mounted) {
        setState(() => _error = 'The credential could not be removed.');
      }
    }
  }

  Future<void> _toggleConsent(String category) async {
    final next = _consent.toJson();
    next[category] = !next[category]!;
    setState(() => _consent = AssistantConsent.fromJson(next));
    await ref.read(storeProvider).setSetting(SK.aiConsent, jsonEncode(next));
  }

  /// Only the ticked categories. Read from the store at the moment of sending.
  Future<JsonMap> _approvedContext() async {
    if (!_consent.any) return const {};
    final store = ref.read(storeProvider);
    final logs = await store.dailyLogs();
    final settings = await store.settings();
    final length = num.tryParse(settings[SK.cycleLength] ?? '');
    return buildApprovedAssistantContext(
      AssistantContextSource(
        logs: logs,
        periodStarts: periodStartsFromLogs(logs),
        ovulations: ovulationsFromLogs(logs),
        goal: settings[SK.goal] ?? 'cycle',
        today: ref.read(todayProvider),
        pregnancyLMP: settings[SK.pregnancyLMP],
        baselineCycleLength: length == 0 ? null : length,
      ),
      _consent,
    );
  }

  Future<void> _send([String? starter]) async {
    final text = (starter ?? _message.text).trim();
    if (text.isEmpty || _busy) return;
    final key = _key;
    if (key == null) {
      setState(() {
        _setupOpen = true;
        _error = _info.missingForMessage;
      });
      return;
    }
    final urgent = screenAssistantUrgency(text);
    setState(() {
      _messages = [
        ..._messages,
        (fromUser: true, content: text),
        if (urgent != null) (fromUser: false, content: urgent.response),
      ];
      _message.clear();
      _error = null;
      _notice = urgent == null ? null : 'This safety message was generated on device; no provider request was made.';
      _busy = urgent == null;
    });
    _scrollToEnd();
    if (urgent != null) return;

    String? reply;
    var error = 'Something went wrong.';
    try {
      reply = await ref
          .read(assistantProvider)
          .ask(
            provider: _provider,
            key: key,
            model: _model,
            history: _messages,
            context: await _approvedContext(),
          );
    } on AssistantException catch (reason) {
      error = reason.message;
    } on Object {
      // Shown as the general message above.
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (reply == null) {
        _error = error;
      } else {
        _messages = [..._messages, (fromUser: false, content: reply)];
      }
    });
    _scrollToEnd();
  }

  void _scrollToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    MediaQuery.disableAnimationsOf(context)
        ? _scroll.jumpTo(end)
        : _scroll.animateTo(
            end,
            duration: const Duration(milliseconds: 320),
            curve: AppMotion.easeOut,
          );
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PaperBackground(
      washes: const [
        RadialGradient(
          center: Alignment(0.92, -1.08),
          radius: 0.7,
          colors: [Color(0x4AF6B4BD), Color(0x00F6B4BD)],
        ),
        RadialGradient(
          center: Alignment(-1.16, 0.64),
          radius: 0.7,
          colors: [Color(0x6BCAE7E1), Color(0x00CAE7E1)],
        ),
      ],
      child: Column(
        children: [
          _header(context),
          if (_loading)
            const Expanded(
              child: Center(child: Text('Preparing your private space…')),
            )
          else if (_setupOpen)
            Expanded(child: _setup())
          else ...[
            _contextPanel(),
            Expanded(child: _thread()),
            _Composer(
              controller: _message,
              busy: _busy,
              onSend: () => unawaited(_send()),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _header(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(
      16,
      8 + MediaQuery.paddingOf(context).top,
      16,
      10,
    ),
    decoration: const BoxDecoration(
      color: Color(0xE8FBF7F0),
      border: Border(bottom: BorderSide(color: AppColors.lineSoft)),
    ),
    child: Row(
      spacing: 10,
      children: [
        BackSquare(label: 'Close', onTap: () => Navigator.of(context).pop()),
        Expanded(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 9,
            children: [
              const SelenyaMark(size: 25),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Kicker('Private companion', AppColors.ink500),
                    Semantics(
                      header: true,
                      child: Text(
                        'Selenya AI',
                        style: AppText.display(20, weight: 500, height: 1.1),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Pressable(
          label: _setupOpen ? 'Close AI settings' : 'Open AI settings',
          selected: _setupOpen,
          scale: 0.94,
          onTap: () => setState(() => _setupOpen = !_setupOpen),
          child: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: _setupOpen ? AppColors.rose100 : const Color(0xB8FFFDF9),
              border: Border.all(
                color: _setupOpen ? AppColors.rose200 : AppColors.lineSoft,
              ),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              Icons.more_horiz,
              size: 22,
              color: _setupOpen ? AppColors.rose700 : AppColors.ink800,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _centred(
    double width,
    Widget child, {
    Alignment alignment = Alignment.center,
  }) => Align(
    alignment: alignment,
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: child,
    ),
  );

  Widget _setup() => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      18,
      20,
      18,
      28 + MediaQuery.paddingOf(context).bottom,
    ),
    child: _centred(
      540,
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 15,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              const SectionLabel('Connection'),
              Semantics(
                header: true,
                child: Text(
                  'Choose where answers come from',
                  style: AppText.display(
                    29,
                    weight: 500,
                    height: 1.04,
                    tracking: -0.035,
                  ),
                ),
              ),
              Text(
                'Your key stays on this device. Selenya never ships a shared key.',
                style: AppText.sans(11, color: AppColors.ink500, height: 1.5),
              ),
              const SizedBox(height: 4),
              for (final id in _providers.keys) _providerCard(id),
            ],
          ),
          _credentials(),
          if (_notice case final notice?) _Banner(notice),
          if (_error case final error?) _Banner(error, error: true),
          CtaButton('Save connection', onTap: () => unawaited(_save())),
        ],
      ),
    ),
  );

  Widget _providerCard(String id) {
    final info = _providers[id]!;
    final selected = id == _provider;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Pressable(
        label: '${info.name}, ${info.detail}',
        excludeChildSemantics: true,
        selected: selected,
        scale: 0.985,
        onTap: () => unawaited(_choose(id)),
        child: Container(
          constraints: const BoxConstraints(minHeight: 82),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: selected ? AppColors.rose100 : const Color(0xC2FFFDF9),
            border: Border.all(
              color: selected ? AppColors.rose400 : AppColors.lineSoft,
            ),
            borderRadius: BorderRadius.circular(17),
          ),
          child: Row(
            spacing: 9,
            children: [
              Container(
                width: 35,
                height: 35,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? AppColors.rose600 : AppColors.rose100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  info.icon,
                  textScaler: TextScaler.noScaling,
                  style: AppText.sans(
                    17,
                    color: selected ? AppColors.onAccent : AppColors.rose700,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(info.name, style: AppText.sans(12, weight: 700)),
                    Text(
                      info.detail,
                      style: AppText.sans(9, color: AppColors.ink500),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _credentials() {
    final hint = AppText.sans(10, color: AppColors.ink500, height: 1.5);
    final models = switch (_provider) {
      'anthropic' => anthropicModels,
      'openrouter' => openRouterFreeModels,
      _ => null,
    };
    return AppCard(
      radius: 20,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 13,
        children: [
          AppField(
            label: _info.keyLabel,
            child: TextField(
              controller: _keyInput,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                hintText: _key == null
                    ? _info.keyHint
                    : 'Saved securely · enter to replace',
              ),
            ),
          ),
          if (_provider == 'anthropic') ...[
            if (_key case final key?)
              Text(
                'Currently using ${anthropicCredential(key) == AnthropicCredential.cliToken ? 'a Claude CLI subscription token' : 'a console API key'}.',
                style: hint,
              ),
            const Divider(height: 1, color: AppColors.lineSoft),
            _CliHelp(hint: hint),
          ],
          if (_provider == 'openrouter')
            Text(
              'Get a key at openrouter.ai/keys. Only free-tier models are offered here, so this never bills your OpenRouter account.',
              style: hint,
            ),
          AppField(
            label: 'Model',
            child: models == null
                ? TextField(
                    controller: _modelInput,
                    autocorrect: false,
                    onChanged: (value) => _model = value,
                  )
                : DropdownButtonFormField<String>(
                    key: ValueKey(_provider),
                    initialValue: _model,
                    isExpanded: true,
                    items: [
                      for (final model in models)
                        DropdownMenuItem(
                          value: model.id,
                          child: Text(
                            model.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) => _model = value!,
                  ),
          ),
          Text(
            'Storage: $_vaultLabel. Credentials never enter the cycle database or a backup.',
            style: hint,
          ),
          if (_key != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Pressable(
                onTap: () => unawaited(_removeKey()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Remove saved credential',
                    style: AppText.sans(
                      11,
                      weight: 700,
                      color: AppColors.red500,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _contextPanel() {
    final shared = _consent.toJson().values.where((on) => on).length;
    final summary = shared == 0
        ? 'Nothing shared'
        : '$shared categor${shared == 1 ? 'y' : 'ies'} selected';
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 9, 14, 0),
      constraints: const BoxConstraints(maxWidth: 552),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        border: Border.all(
          color: _contextOpen ? const Color(0x332F8584) : AppColors.lineSoft,
        ),
        borderRadius: BorderRadius.circular(19),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: _contextOpen,
            child: Pressable(
              label: 'Tracker context for ${_info.name}. $summary',
              excludeChildSemantics: true,
              scale: 1,
              onTap: () => setState(() => _contextOpen = !_contextOpen),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 10,
                ),
                child: Row(
                  spacing: 9,
                  children: [
                    const _MarkTile(36, radius: 12, mark: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(
                            'Tracker context',
                            style: AppText.sans(12, weight: 700),
                          ),
                          Text(
                            summary,
                            style: AppText.sans(9.5, color: AppColors.ink500),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.rose100,
                        border: Border.all(color: const Color(0x1CD64B68)),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: _Kicker(_info.name, AppColors.rose700),
                    ),
                    Icon(
                      _contextOpen
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      size: 20,
                      color: AppColors.ink500,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_contextOpen)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.4,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(9, 0, 9, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 6,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(7, 4, 7, 3),
                      child: Text.rich(
                        TextSpan(
                          text: 'Choose what travels with your next message. ',
                          style: AppText.sans(
                            10,
                            weight: 700,
                            color: AppColors.ink800,
                            height: 1.4,
                          ),
                          children: [
                            TextSpan(
                              text: 'Nothing is attached unless you select it here.',
                              style: AppText.sans(9, color: AppColors.ink500),
                            ),
                          ],
                        ),
                      ),
                    ),
                    for (final category in _categories)
                      _ConsentRow(
                        title: category.title,
                        detail: category.detail,
                        value: _consent.toJson()[category.key]!,
                        onTap: () => unawaited(_toggleConsent(category.key)),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _thread() => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: math.max(0, box.maxHeight - 38)),
        child: _centred(
          544,
          Column(
            spacing: 11,
            children: [
              if (_messages.isEmpty)
                _Empty(onPick: (text) => unawaited(_send(text))),
              for (final (index, message) in _messages.indexed)
                Semantics(
                  liveRegion: index == _messages.length - 1,
                  child: _Bubble(message),
                ),
              if (_busy) const _Thinking(),
              if (_notice case final notice?) _Banner(notice),
              if (_error case final error?) _Banner(error, error: true),
            ],
          ),
          alignment: _messages.isEmpty ? Alignment.center : Alignment.topCenter,
        ),
      ),
    ),
  );
}

class _Kicker extends StatelessWidget {
  const _Kicker(this.text, this.color);
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    semanticsLabel: text,
    style: AppText.sans(
      8,
      weight: 850,
      color: color,
      tracking: 0.1,
      height: 1.2,
    ),
  );
}

class _MarkTile extends StatelessWidget {
  const _MarkTile(this.size, {required this.radius, required this.mark});
  final double size;
  final double radius;
  final double mark;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.teal100,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: SelenyaMark(size: mark, color: AppColors.teal700),
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner(this.text, {this.error = false});
  final String text;
  final bool error;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxWidth: 460),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: error ? const Color(0xF0FCE8E6) : const Color(0xE6E5F2EE),
        border: Border.all(
          color: error ? const Color(0x21C94747) : const Color(0x1F2F8584),
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: AppText.sans(
          10.5,
          color: error ? const Color(0xFF9C3434) : AppColors.teal700,
          height: 1.45,
        ),
      ),
    ),
  );
}

/// How to get a token for a Claude subscription. Closed until asked for.
class _CliHelp extends StatefulWidget {
  const _CliHelp({required this.hint});
  final TextStyle hint;
  @override
  State<_CliHelp> createState() => _CliHelpState();
}

class _CliHelpState extends State<_CliHelp> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Semantics(
        expanded: _open,
        child: Pressable(
          scale: 1,
          onTap: () => setState(() => _open = !_open),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 42),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Use your Claude subscription instead (CLI login)',
                style: AppText.sans(15, weight: 800, height: 1.4),
              ),
            ),
          ),
        ),
      ),
      if (_open) ...[
        Text(
          'Selenya runs on a phone, so it cannot run the claude CLI the way a server can. Run this once on a computer where you are signed in:',
          style: widget.hint,
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0x0F2B2024),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const SelectableText(
            'claude setup-token',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 13,
              color: AppColors.ink900,
            ),
          ),
        ),
        Text(
          'Paste the sk-ant-oat… token it prints into the field above. Selenya sends it as an OAuth bearer credential, so answers are billed to your Claude subscription rather than to API credits. The token expires — rerun the command to refresh it.',
          style: widget.hint,
        ),
      ],
    ],
  );
}

class _ConsentRow extends StatelessWidget {
  const _ConsentRow({
    required this.title,
    required this.detail,
    required this.value,
    required this.onTap,
  });
  final String title;
  final String detail;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: '$title. $detail',
    excludeChildSemantics: true,
    toggled: value,
    scale: 0.985,
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: value ? const Color(0xE0E5F2EE) : const Color(0xADF7F0E8),
        border: Border.all(
          color: value ? const Color(0x2B2F8584) : const Color(0x00000000),
        ),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(title, style: AppText.sans(11, weight: 700)),
                Text(
                  detail,
                  style: AppText.sans(9, color: AppColors.ink500, height: 1.4),
                ),
              ],
            ),
          ),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 38,
            height: 22,
            padding: const EdgeInsets.all(3),
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(
              color: value ? AppColors.teal600 : const Color(0x1C523941),
              borderRadius: BorderRadius.circular(99),
            ),
            child: const CircleAvatar(
              radius: 7.5,
              backgroundColor: AppColors.paper50,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onPick});
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 430),
    child: Column(
      children: [
        const SizedBox(height: 12),
        const ExcludeSemantics(
          child: CustomPaint(
            foregroundPainter: _OrbPainter(),
            child: SizedBox.square(
              dimension: 68,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.36, -0.5),
                    radius: 0.5,
                    colors: [Color(0xFFFFFAFA), AppColors.rose100],
                  ),
                  borderRadius: BorderRadius.all(Radius.circular(23)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x1AB83E58),
                      offset: Offset(0, 13),
                      blurRadius: 28,
                    ),
                  ],
                ),
                child: Center(child: SelenyaMark(size: 38)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        const _Kicker('Private by design', AppColors.teal700),
        const SizedBox(height: 7),
        ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.textScalerOf(context).scale(230),
          ),
          child: Semantics(
            header: true,
            child: Text(
              'What would you like to understand?',
              textAlign: TextAlign.center,
              style: AppText.display(
                28,
                weight: 500,
                height: 1.05,
                tracking: -0.035,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240),
          child: Text(
            'Ask a general question, or selectively share tracker context for a more personal answer.',
            textAlign: TextAlign.center,
            style: AppText.sans(11, color: AppColors.ink500, height: 1.5),
          ),
        ),
        const SizedBox(height: 18),
        for (final starter in _starters)
          Padding(
            padding: const EdgeInsets.only(bottom: 7),
            child: Pressable(
              onTap: () => onPick(starter),
              scale: 0.985,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
                decoration: BoxDecoration(
                  color: const Color(0xDEFFFEFB),
                  border: Border.all(color: AppColors.lineSoft),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Row(
                  spacing: 9,
                  children: [
                    Expanded(
                      child: Text(
                        starter,
                        style: AppText.sans(
                          11.5,
                          weight: 700,
                          color: AppColors.ink800,
                          height: 1.35,
                        ),
                      ),
                    ),
                    Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.rose100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const LineIcon(
                        'M7 17 17 7M9 7h8v8',
                        size: 16,
                        strokeWidth: 1.75,
                        color: AppColors.rose600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Two rings and two dots around the mark.
class _OrbPainter extends CustomPainter {
  const _OrbPainter();
  @override
  void paint(Canvas canvas, Size size) {
    void ring(double degrees, Size oval, Color color) {
      canvas
        ..save()
        ..translate(size.width / 2, size.height / 2)
        ..rotate(degrees * math.pi / 180)
        ..drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: oval.width,
            height: oval.height,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = color,
        )
        ..restore();
    }

    ring(-22, Size(size.width - 10, size.height + 16), const Color(0x21D64B68));
    ring(17, Size(size.width + 18, size.height - 14), const Color(0x212F8584));
    canvas
      ..drawCircle(
        Offset(size.width - 3, -1),
        3.5,
        Paint()..color = AppColors.yellow500,
      )
      ..drawCircle(
        Offset(size.width - 62, 47),
        2.5,
        Paint()..color = AppColors.teal500,
      );
  }

  @override
  bool shouldRepaint(_OrbPainter old) => false;
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message);
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.fromUser;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: 0.86,
        child: Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          heightFactor: 1,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 430),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: mine ? AppColors.rose600 : const Color(0xF0FFFEFB),
              border: Border.all(
                color: mine ? const Color(0x1F8E273E) : AppColors.lineSoft,
              ),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(mine ? 18 : 6),
                bottomRight: Radius.circular(mine ? 6 : 18),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                if (!mine) const _MarkTile(22, radius: 8, mark: 14),
                Flexible(
                  child: SelectableText(
                    message.content,
                    style: AppText.sans(
                      13,
                      color: mine ? AppColors.onAccent : AppColors.ink800,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Thinking extends StatelessWidget {
  const _Thinking();
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Selenya is thinking',
    liveRegion: true,
    excludeSemantics: true,
    child: Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xF0FFFEFB),
          border: Border.all(color: AppColors.lineSoft),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            const _MarkTile(22, radius: 8, mark: 14),
            Text('Thinking…', style: AppText.sans(11, color: AppColors.ink500)),
          ],
        ),
      ),
    ),
  );
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.busy,
    required this.onSend,
  });
  final TextEditingController controller;
  final bool busy;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.fromLTRB(
      14,
      8,
      14,
      9 + MediaQuery.paddingOf(context).bottom,
    ),
    decoration: const BoxDecoration(
      color: Color(0xF0FBF7F0),
      border: Border(top: BorderSide(color: AppColors.lineSoft)),
    ),
    child: Column(
      spacing: 5,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 552, minHeight: 50),
          padding: const EdgeInsets.fromLTRB(13, 4, 4, 4),
          decoration: BoxDecoration(
            color: const Color(0xF5FFFEFB),
            border: Border.all(color: AppColors.lineMedium),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 7,
            children: [
              Expanded(
                child: Semantics(
                  label: 'Message Selenya',
                  child: TextField(
                    controller: controller,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    textCapitalization: TextCapitalization.sentences,
                    onSubmitted: (_) => onSend(),
                    style: AppText.sans(16, height: 1.35),
                    decoration: const InputDecoration(
                      hintText: 'Message Selenya…',
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 10),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) {
                  final ready = !busy && value.text.trim().isNotEmpty;
                  return Pressable(
                    label: 'Send message',
                    scale: 0.92,
                    onTap: ready ? onSend : null,
                    child: Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: ready ? AppColors.rose600 : AppColors.paper200,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: LineIcon(
                        'M12 18V6m-5 5 5-5 5 5',
                        size: 21,
                        strokeWidth: 2,
                        color: ready ? AppColors.onAccent : AppColors.ink300,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        Text(
          'Educational support only · not diagnosis or emergency care',
          textAlign: TextAlign.center,
          style: AppText.sans(8.5, weight: 650, color: AppColors.ink500),
        ),
      ],
    ),
  );
}
