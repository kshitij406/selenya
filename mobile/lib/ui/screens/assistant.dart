import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device_facts.dart';
import '../../app/providers.dart';
import '../../data/assistant_client.dart';
import '../../domain/assistant_context.dart';
import '../../domain/assistant_models.dart';
import '../../domain/assistant_safety.dart';
import '../../domain/daily_log.dart';
import '../../domain/engine/day_safety.dart';
import '../../domain/engine/forecast.dart';
import '../../domain/setting_keys.dart';
import '../../services/secure_vault.dart';
import '../components/dialogs.dart';
import '../design/grow_route.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/fields.dart';
import '../design/glyphs.dart';
import '../design/loading.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'page_actions.dart';
import 'urgent_help.dart';

typedef _Provider = ({
  String name,

  /// Who else gets the messages.
  String? passesOn,
  String detail,
  String keyName,
  String keyPrefix,
  String keyLabel,
  String keyHint,
  String? keyHelp,
  String wrongKey,
  String missingKey,
  String removed,
});

const Map<String, _Provider> _providers = {
  'anthropic': (
    name: 'Anthropic',
    passesOn: null,
    detail: 'Cloud · your key',
    keyName: SecureSecretKeys.anthropicApiKey,
    keyPrefix: 'sk-ant-',
    keyLabel: 'Anthropic API key',
    keyHint: 'sk-ant-api…',
    keyHelp: 'Create a key for Selenya at console.anthropic.com. A Claude subscription does not include API use.',
    wrongKey: 'Anthropic API keys start with sk-ant-.',
    missingKey: 'Add an Anthropic API key, or choose another provider.',
    removed: 'Anthropic credential removed from this device. Revoke it in the Anthropic console to invalidate it everywhere.',
  ),
  'openai': (
    name: 'OpenAI',
    passesOn: null,
    detail: 'Cloud · your key',
    keyName: SecureSecretKeys.openAiApiKey,
    keyPrefix: 'sk-',
    keyLabel: 'OpenAI project API key',
    keyHint: 'sk-proj-…',
    keyHelp: null,
    wrongKey: 'That does not look like an OpenAI API key.',
    missingKey: 'Add an OpenAI project key, or choose another provider.',
    removed: 'OpenAI key removed from secure storage.',
  ),
  'openrouter': (
    name: 'OpenRouter',
    passesOn: 'which passes them to the company that runs the chosen model',
    detail: 'Many models · your key',
    keyName: SecureSecretKeys.openRouterApiKey,
    keyPrefix: 'sk-or-',
    keyLabel: 'OpenRouter API key',
    keyHint: 'sk-or-v1-…',
    keyHelp: 'Get a key at openrouter.ai/keys. Only free-tier models are offered here, so this never bills your OpenRouter account.',
    wrongKey:
        'That does not look like an OpenRouter API key (expected sk-or-…).',
    missingKey: 'Add an OpenRouter API key, or choose another provider.',
    removed: 'OpenRouter key removed from secure storage.',
  ),
};

const _categories = [
  (
    key: 'cycle',
    title: 'Cycle summary',
    detail: 'Period start dates and the current estimate',
    glyph: Glyphs.cycles,
  ),
  (
    key: 'symptoms',
    title: 'Symptoms and mood',
    detail: 'Also sleep, medicine and other relief, from up to 30 recent days',
    glyph: Glyphs.cramps,
  ),
  (
    key: 'fertility',
    title: 'Fertility and intimacy',
    detail: 'Temperature, tests, discharge, sex, contraception and pregnancy timing · Sensitive',
    glyph: Glyphs.fertile,
  ),
  (
    key: 'notes',
    title: 'Private notes',
    detail: 'Up to 12 recent notes · Sensitive',
    glyph: Glyphs.edit,
  ),
];

const _starters = [
  'What can change cycle length?',
  'Help me prepare questions for my doctor.',
  'Explain my fertile-window estimate.',
];

const _disclaimer =
    'Educational support only · not diagnosis or emergency care';
const _loadFailure = 'Could not load AI settings.';

typedef _Connection = ({String provider, String model, String? key});

/// A saved model that is no longer offered falls back to the default.
String _offeredModel(String provider, String model) {
  final offered = switch (provider) {
    'anthropic' => anthropicModels,
    'openrouter' => openRouterFreeModels,
    _ => null,
  };
  if (model.isEmpty) return defaultModelFor(provider);
  return offered == null || offered.any((item) => item.id == model)
      ? model
      : defaultModelFor(provider);
}

Future<String?> _savedKey(SecureVault vault, String provider) async {
  final key = await vault.read(_providers[provider]!.keyName);
  return key == null || key.isEmpty ? null : key;
}

Future<_Connection> _readConnection(WidgetRef ref) async {
  final store = ref.read(storeProvider);
  final vault = ref.read(vaultProvider);
  final settings = await store.settings();
  final saved = settings[SK.aiProvider];
  final provider = _providers.containsKey(saved) ? saved! : 'anthropic';
  // Early versions kept the OpenAI key in the database.
  if (settings[SK.aiKey] case final legacy? when legacy.isNotEmpty) {
    await vault.write(SecureSecretKeys.openAiApiKey, legacy);
    await store.removeSetting(SK.aiKey);
  }
  return (
    provider: provider,
    model: _offeredModel(provider, settings[SK.aiModel] ?? ''),
    key: await _savedKey(vault, provider),
  );
}

String _sharedSummary(AssistantConsent consent) {
  final shared = consent.toJson().values.where((on) => on).length;
  return shared == 0
      ? 'Nothing shared'
      : '$shared categor${shared == 1 ? 'y' : 'ies'} selected';
}

/// Gives back what the page has to say once it is closed.
Future<String?> _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(GrowRoute<String>(builder: (_) => page));

/// The chat, or what the assistant is until there is a key to chat with.
class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});
  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _message = TextEditingController();
  final _scroll = ScrollController();

  _Connection? _connection;
  AssistantConsent _consent = AssistantConsent.none;
  List<ChatMessage> _messages = const [];

  /// What a provider may see. A question that was answered on this phone is
  /// not in here, so a later question cannot take it along.
  final _history = <ChatMessage>[];
  bool _loading = true;

  /// A question is on its way.
  bool _busy = false;

  /// Another page may have changed the connection, so nothing is sent yet.
  bool _away = false;

  /// A safety message is on the page, which then stays plain.
  bool _urgent = false;
  String? _error;
  String? _notice;

  // Read when the page closes, when `ref` can no longer be used.
  late final _container = ProviderScope.containerOf(context, listen: false);

  @override
  void initState() {
    super.initState();
    // The phone keeps a picture of the last page for the app switcher.
    unawaited(_container.read(deviceProvider).hidePages(hide: true));
    unawaited(_load());
  }

  @override
  void dispose() {
    unawaited(
      _container
          .read(deviceProvider)
          .hidePages(hide: _container.read(pinSetProvider)),
    );
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final connection = await _readConnection(ref);
      final settings = await ref.read(storeProvider).settings();
      if (!mounted) return;
      setState(() {
        _connection = connection;
        _consent = parseAssistantConsent(settings[SK.aiConsent]);
        _loading = false;
        _away = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _connection = null;
        _error = _loadFailure;
        _loading = false;
        _away = false;
      });
    }
  }

  Future<void> _open(Widget page) async {
    setState(() => _away = true);
    final said = await _push(context, page);
    if (!mounted) return;
    setState(() {
      _error = null;
      _notice = said;
    });
    await _load();
  }

  /// Only the ticked categories. Read from the store at the moment of sending.
  Future<JsonMap> _approvedContext() async {
    final store = ref.read(storeProvider);
    final settings = await store.settings();
    final consent = parseAssistantConsent(settings[SK.aiConsent]);
    if (!consent.any) return const {};
    final logs = await store.dailyLogs();
    final forecast = Forecast(
      today: ref.read(todayProvider),
      logs: logs,
      profile: await store.healthProfile(),
      regimens: await store.contraceptionRegimens(),
      settings: settings,
    );
    return buildApprovedAssistantContext(
      AssistantContextSource(
        logs: logs,
        periodStarts: forecast.periodStarts,
        goal: settings[SK.goal] ?? 'cycle',
        today: forecast.today,
        pregnancyLMP: settings[SK.pregnancyLMP],
        prediction: forecast.prediction,
      ),
      consent,
    );
  }

  /// From the goal and the logged tests, or from what was said before in this chat.
  bool _pregnancyKnown() =>
      pregnancyStatusOn(
            ref.read(todayProvider),
            ref.read(profileProvider).value,
            ref.read(logsProvider).value ?? const [],
          ) !=
          'none' ||
      _messages.any(
        (message) => message.fromUser && mentionsPregnancy(message.content),
      );

  Future<void> _send([String? starter]) async {
    final text = (starter ?? _message.text).trim();
    if (text.isEmpty || _busy || _away) return;
    // Before anything about a key, so that nobody has to set one up first.
    final urgent = screenAssistantUrgency(
      text,
      pregnancyPossible: _pregnancyKnown(),
    );
    final connection = _connection;
    final key = connection?.key;
    if (urgent == null &&
        (connection == null || key == null || isSubscriptionToken(key))) {
      setState(() {
        _error = null;
        _notice = 'Your question was not sent, and nobody has read it. Set up the assistant to get an answer. If you may need care, do not wait: open “Need urgent help?”.';
      });
      return;
    }
    if (urgent == null) {
      if (!ref.read(assistantAllowedProvider)) return;
      _history.add((fromUser: true, content: text));
    }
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
      _urgent = _urgent || urgent != null;
    });
    _scrollToEnd();
    if (urgent != null || connection == null || key == null) return;

    String? reply;
    var error = 'Something went wrong.';
    try {
      reply = await ref
          .read(assistantProvider)
          .ask(
            provider: connection.provider,
            key: key,
            model: connection.model,
            history: [..._history],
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
        _history.add((fromUser: false, content: reply));
        _messages = [..._messages, (fromUser: false, content: reply)];
      }
    });
    _scrollToEnd();
  }

  void _scrollToEnd() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!_scroll.hasClients) return;
    final end = _scroll.position.maxScrollExtent;
    Motion.reduced(context)
        ? _scroll.jumpTo(end)
        : _scroll.animateTo(
            end,
            duration: Motion.standard.settling,
            curve: Motion.easeOut,
          );
  });

  /// Someone who may not use the assistant can still take a key off the phone.
  Future<void> _removeKeys() async {
    var removed = true;
    try {
      for (final name in aiKeyNames.values) {
        await ref.read(vaultProvider).delete(name);
      }
      await ref.read(storeProvider).removeSetting(SK.aiKey);
    } on Object {
      removed = false;
    }
    if (!mounted) return;
    ref.invalidate(deviceFactsProvider);
    setState(
      () => _notice = removed
          ? 'The saved key was removed.'
          : 'The credential could not be removed.',
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _Loading();
    if (!ref.watch(assistantAllowedProvider)) return _adultsOnly();
    final connection = _connection;
    final key = connection?.key;
    // The original app saved subscription tokens, which no longer work.
    final token = key != null && isSubscriptionToken(key);
    return connection == null || key == null || token
        ? _introduction(token: token)
        : _chat(connection);
  }

  Widget _adultsOnly() {
    final hasKey =
        ref.watch(deviceFactsProvider).value?.aiKeys.isNotEmpty ?? false;
    return SubScreen(
      title: 'Assistant',
      close: true,
      plain: true,
      bottom: const UrgentHelpRow(),
      children: [
        NoticeCard(
          title: 'For adults only',
          text: ref.watch(partnerViewProvider).active
              ? 'This phone shows someone else’s data, so Selenya cannot tell how old you are. The assistant stays off.'
              : 'The assistant is only for people aged 18 or over. Selenya goes by your birth year, so it opens in the year after you turn 18. Without a birth year it stays off.',
          glyph: Glyphs.lock,
          small: hasKey
              ? 'Your saved key stays on this phone and is not used.'
              : null,
        ),
        if (hasKey)
          PillButton(
            'Remove saved key',
            look: ButtonLook.plain,
            onTap: _removeKeys,
          ),
        if (_notice case final notice?)
          Semantics(
            liveRegion: true,
            child: Text(
              notice,
              style: TypeScale.small.copyWith(color: Palette.of(context).soft),
            ),
          ),
      ],
    );
  }

  Widget _introduction({required bool token}) => SubScreen(
    title: 'Assistant',
    close: true,
    plain: _urgent,
    scroll: _scroll,
    note: 'Ask questions about cycles and health.',
    bottom: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: Space.s8,
      children: [
        // Makes room for what is typed.
        if (!TypeScale.isLarge(context) &&
            MediaQuery.viewInsetsOf(context).bottom == 0)
          _setUpButton(),
        _Composer(
          controller: _message,
          busy: _busy,
          onSend: () => unawaited(_send()),
        ),
      ],
    ),
    children: [
      if (token)
        const NoticeCard(
          title: 'Add a new key',
          text: subscriptionTokenMessage,
          glyph: Glyphs.warning,
        ),
      const RowsCard(
        rows: [
          TextRow(
            title: 'What it is',
            text: 'An AI model that answers your questions. It is not part of Selenya: a company you choose runs it, and you use your own key from that company.',
          ),
          TextRow(
            title: 'What leaves this phone',
            text: 'Nothing until you send a question. Then the question, the recent chat and your key are sent. Your tracker data is added only if you turn it on.',
          ),
          TextRow(
            title: 'Who gets it',
            text: 'Anthropic, OpenAI or OpenRouter, whichever you choose. OpenRouter passes your question to the model you pick.',
          ),
        ],
      ),
      if (TypeScale.isLarge(context)) _setUpButton(),
      ..._thread(Palette.of(context).soft),
    ],
  );

  Widget _setUpButton() => PillButton(
    'Set up the assistant',
    look: ButtonLook.dark,
    onTap: () => _open(const _SettingsPage()),
  );

  Widget _chat(_Connection connection) {
    final soft = Palette.of(context).soft;
    final company = _SentTo(_providers[connection.provider]!);
    // A small phone with an open keyboard has no room for it by the box.
    final room =
        MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom >
        (TypeScale.isLarge(context) ? 500 : 360);
    return SubScreen(
      title: 'Assistant',
      close: true,
      plain: _urgent,
      scroll: _scroll,
      note: 'Answers come from ${_providers[connection.provider]!.name}',
      trailing: RoundButton(
        color: Palette.of(context).card,
        glyph: Glyphs.settings,
        label: 'Open AI settings',
        onTap: () => _open(const _SettingsPage()),
      ),
      bottom: _Composer(
        above: room ? company : null,
        controller: _message,
        busy: _busy,
        onSend: () => unawaited(_send()),
      ),
      children: [
        RowsCard(
          rows: [
            CardRow(
              title: 'What to share',
              text: _sharedSummary(_consent),
              glyph: Glyphs.share,
              onTap: () => _open(const _SharingPage()),
            ),
          ],
        ),
        if (_messages.isEmpty) ...[
          const SectionTitle('What would you like to understand?'),
          Padding(
            padding: EdgeInsets.zero,
            child: Text(
              'Ask a general question, or share some tracker data for a more personal answer.',
              style: TypeScale.small.copyWith(color: soft),
            ),
          ),
          RowsCard(
            rows: [
              for (final starter in _starters)
                CardRow(
                  title: starter,
                  glyph: Glyphs.help,
                  onTap: () => unawaited(_send(starter)),
                ),
            ],
          ),
        ],
        ..._thread(soft),
        if (!room) company,
      ],
    );
  }

  /// What was said, and what the app has to say about it.
  List<Widget> _thread(Color soft) => [
    for (final (index, message) in _messages.indexed)
      Semantics(
        liveRegion: index == _messages.length - 1,
        child: _Bubble(message),
      ),
    if (_busy)
      Semantics(
        label: 'Selenya is thinking',
        liveRegion: true,
        excludeSemantics: true,
        child: Align(
          alignment: Alignment.centerLeft,
          child: _BubbleBox(
            mine: false,
            child: Text(
              'Thinking…',
              style: TypeScale.body.copyWith(color: soft),
            ),
          ),
        ),
      ),
    if (_notice case final notice?)
      Semantics(
        liveRegion: true,
        child: Padding(
          padding: EdgeInsets.zero,
          child: Text(notice, style: TypeScale.small.copyWith(color: soft)),
        ),
      ),
    if (_error case final error?)
      Semantics(
        liveRegion: true,
        child: NoticeCard(
          title: _connection == null ? 'Not loaded' : 'No answer',
          text: error,
          glyph: Glyphs.warning,
        ),
      ),
    if (TypeScale.isLarge(context)) const _Disclaimer(),
  ];
}

/// Waiting can take long when the secure storage does not answer.
class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Scaffold(
    body: Stack(
      fit: StackFit.expand,
      children: [
        LoadingPage(label: 'Loading the assistant'),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            minimum: EdgeInsets.all(Space.side),
            child: UrgentHelpRow(),
          ),
        ),
      ],
    ),
  );
}

class _Disclaimer extends StatelessWidget {
  const _Disclaimer();

  @override
  Widget build(BuildContext context) => Text(
    _disclaimer,
    textAlign: TextAlign.center,
    style: TypeScale.caption.copyWith(color: Palette.of(context).soft),
  );
}

/// Who gets what is typed here.
class _SentTo extends StatelessWidget {
  const _SentTo(this.provider);
  final _Provider provider;

  @override
  Widget build(BuildContext context) => Text(
    'Messages are sent to ${[provider.name, ?provider.passesOn].join(', ')}. Don’t include anything you need to keep private.',
    textAlign: TextAlign.center,
    style: TypeScale.small.copyWith(color: Palette.of(context).soft),
  );
}

class _BubbleBox extends StatelessWidget {
  const _BubbleBox({required this.mine, required this.child});
  final bool mine;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: Space.s16,
        vertical: Space.s12,
      ),
      decoration: BoxDecoration(
        color: mine ? p.ink : p.card,
        borderRadius: BorderRadius.circular(Corner.card),
      ),
      child: child,
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message);
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final mine = message.fromUser;
    return Padding(
      padding: EdgeInsets.only(
        left: mine ? Space.s48 : 0,
        right: mine ? 0 : Space.s24,
      ),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: _BubbleBox(
          mine: mine,
          child: SelectableText(
            message.content,
            style: TypeScale.body.copyWith(color: mine ? p.card : p.ink),
          ),
        ),
      ),
    );
  }
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.busy,
    required this.onSend,
    this.above,
  });
  final Widget? above;
  final TextEditingController controller;
  final bool busy;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: Space.s8,
    children: [
      const UrgentHelpRow(),
      ?above,
      Container(
        padding: const EdgeInsets.all(Space.s8),
        decoration: BoxDecoration(
          color: Palette.of(context).card,
          borderRadius: BorderRadius.circular(Corner.card),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: Space.s8,
          children: [
            Expanded(
              child: Semantics(
                label: 'Message Selenya',
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: TypeScale.isLarge(context) ? 2 : 4,
                  // The keyboard and password managers may not learn from it.
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  autofillHints: null,
                  textInputAction: TextInputAction.send,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => onSend(),
                  decoration: const InputDecoration(
                    hintText: 'Message Selenya…',
                    hintMaxLines: 1,
                  ),
                ),
              ),
            ),
            ValueListenableBuilder(
              valueListenable: controller,
              builder: (context, value, _) {
                final ready = !busy && value.text.trim().isNotEmpty;
                return RoundButton(
                  glyph: Glyphs.next,
                  label: 'Send message',
                  size: 48,
                  look: ready ? ButtonLook.dark : ButtonLook.plain,
                  onTap: ready ? onSend : null,
                );
              },
            ),
          ],
        ),
      ),
      // Goes with the page where there is little room.
      if (!TypeScale.isLarge(context)) const _Disclaimer(),
    ],
  );
}

/// Provider, key, model, what is shared and removing the saved key.
class _SettingsPage extends ConsumerStatefulWidget {
  const _SettingsPage();
  @override
  ConsumerState<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<_SettingsPage> with PageActions {
  final _keyInput = TextEditingController();
  final _modelInput = TextEditingController();
  String _provider = 'anthropic';
  String _model = defaultAnthropicModel;
  String? _key;
  SecureVaultStatus? _status;
  bool _loading = true;
  String? _error;
  String? _notice;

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
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final connection = await _readConnection(ref);
      final status = await ref.read(vaultProvider).status();
      if (!mounted) return;
      setState(() {
        _provider = connection.provider;
        _model = _modelInput.text = connection.model;
        _key = connection.key;
        _status = status;
        if (isSubscriptionToken(_key ?? '')) _error = subscriptionTokenMessage;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _modelInput.text = _model;
        _error = _loadFailure;
        _loading = false;
      });
    }
  }

  Future<void> _choose(String provider) async {
    final key = await _savedKey(ref.read(vaultProvider), provider);
    if (!mounted) return;
    setState(() {
      _provider = provider;
      _model = _modelInput.text = defaultModelFor(provider);
      _error = null;
      _notice = null;
      _key = key;
      _keyInput.clear();
    });
  }

  Future<void> _save() async {
    if (busy) return;
    setState(() {
      busy = true;
      _error = null;
      _notice = null;
    });
    String? error;
    try {
      final supplied = _keyInput.text.trim();
      if (supplied.isNotEmpty) {
        if (!supplied.startsWith(_info.keyPrefix)) {
          error = _info.wrongKey;
        } else if (isSubscriptionToken(supplied)) {
          error = subscriptionTokenMessage;
        } else {
          await ref.read(vaultProvider).write(_info.keyName, supplied);
        }
      }
      if (error == null) {
        final typed = _provider == 'openai' ? _modelInput.text.trim() : _model;
        final store = ref.read(storeProvider);
        await store.setSetting(SK.aiProvider, _provider);
        await store.setSetting(
          SK.aiModel,
          typed.isEmpty ? defaultModelFor(_provider) : typed,
        );
        if (supplied.isNotEmpty) _key = supplied;
        if (_key == null) error = _info.missingKey;
        ref.invalidate(deviceFactsProvider);
      }
    } on Object {
      error = 'Could not save AI settings.';
    }
    if (!mounted) return;
    setState(() {
      busy = false;
      _error = error;
    });
    if (error != null) return;
    Navigator.of(context).pop('AI connection settings saved.');
  }

  Future<void> _removeKey() => run(() async {
    final info = _info;
    await ref.read(vaultProvider).delete(info.keyName);
    await ref.read(storeProvider).removeSetting(SK.aiKey);
    ref.invalidate(deviceFactsProvider);
    if (mounted) {
      setState(() {
        _key = null;
        _keyInput.clear();
        _error = null;
        _notice = info.removed;
      });
    }
    return null;
  }, failure: 'The credential could not be removed.');

  String get _storage {
    final status = _status;
    final kept = status?.persistence == 'memory'
        ? 'Secure storage is not working on this phone, so your key is kept only until the app closes.'
        : 'Your key is kept in this phone’s secure storage${status?.hardwareBacked ?? false ? ', protected by its hardware' : ''}.';
    return '$kept It is never saved in your cycle records or a backup.';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _Loading();
    final soft = Palette.of(context).soft;
    final models = switch (_provider) {
      'anthropic' => anthropicModels,
      'openrouter' => openRouterFreeModels,
      _ => null,
    };
    final consent = parseAssistantConsent(
      ref.watch(settingsProvider).value?[SK.aiConsent],
    );
    return SubScreen(
      title: 'Assistant settings',
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s8,
        children: [
          const UrgentHelpRow(),
          PillButton('Save connection', look: ButtonLook.dark, onTap: _save),
        ],
      ),
      children: [
        const SectionTitle('Choose where answers come from'),
        RowsCard(
          rows: [
            for (final MapEntry(key: id, value: info) in _providers.entries)
              CheckRow(
                title: info.name,
                text: info.detail,
                selected: id == _provider,
                onTap: () => unawaited(_choose(id)),
              ),
          ],
        ),
        DesignCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s8,
            children: [
              LabelField(
                label: _info.keyLabel,
                controller: _keyInput,
                secret: true,
                hint: _key == null ? _info.keyHint : 'Saved, type to replace',
                help: _info.keyHelp,
              ),
              Text(_storage, style: TypeScale.small.copyWith(color: soft)),
              if (_key != null)
                PillButton(
                  'Remove saved credential',
                  look: ButtonLook.plain,
                  small: true,
                  onTap: _removeKey,
                ),
            ],
          ),
        ),
        if (_notice case final notice?)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: EdgeInsets.zero,
              child: Text(notice, style: TypeScale.small.copyWith(color: soft)),
            ),
          ),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: NoticeCard(
              title: 'Check this',
              text: error,
              glyph: Glyphs.warning,
            ),
          ),
        if (models == null)
          DesignCard(
            child: LabelField(label: 'Model', controller: _modelInput),
          )
        else
          RowsCard(
            title: 'Model',
            rows: [
              for (final model in models)
                CheckRow(
                  title: model.label,
                  selected: model.id == _model,
                  onTap: () => setState(() => _model = model.id),
                ),
            ],
          ),
        RowsCard(
          rows: [
            CardRow(
              title: 'What to share',
              text: _sharedSummary(consent),
              glyph: Glyphs.share,
              onTap: () => _push(context, const _SharingPage()),
            ),
          ],
        ),
      ],
    );
  }
}

/// Which tracker data goes with a question. A tick is saved at once.
class _SharingPage extends ConsumerStatefulWidget {
  const _SharingPage();
  @override
  ConsumerState<_SharingPage> createState() => _SharingPageState();
}

class _SharingPageState extends ConsumerState<_SharingPage> {
  /// What was last ticked here, ahead of the stored copy.
  AssistantConsent? _ticked;

  Future<void> _toggle(AssistantConsent consent, String category) async {
    final next = consent.toJson();
    next[category] = !next[category]!;
    setState(() => _ticked = AssistantConsent.fromJson(next));
    final saved = await trySave(
      context,
      () => ref.read(storeProvider).setSetting(SK.aiConsent, jsonEncode(next)),
    );
    if (!saved && mounted) setState(() => _ticked = consent);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) return const _Loading();
    final consent = _ticked ?? parseAssistantConsent(settings[SK.aiConsent]);
    final values = consent.toJson();
    // Someone else's data is never newly shared, but sharing can be stopped.
    final readOnly = ref.watch(partnerViewProvider).active;
    return SubScreen(
      title: 'What to share',
      note: _sharedSummary(consent),
      bottom: const UrgentHelpRow(),
      children: [
        if (readOnly)
          const NoticeCard(
            title: 'Partner view',
            text: 'This phone shows someone else’s data, so sharing can only be turned off here.',
            glyph: Glyphs.lock,
          ),
        Padding(
          padding: EdgeInsets.zero,
          child: Text(
            'Choose what goes with your next message. Nothing is added unless you turn it on here.',
            style: TypeScale.small.copyWith(color: Palette.of(context).soft),
          ),
        ),
        RowsCard(
          rows: [
            for (final category in _categories)
              SwitchRow(
                title: category.title,
                text: category.detail,
                glyph: category.glyph,
                on: values[category.key]!,
                onChanged: readOnly && !values[category.key]!
                    ? null
                    : (_) => _toggle(consent, category.key),
              ),
          ],
        ),
      ],
    );
  }
}
