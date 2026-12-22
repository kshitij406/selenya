// Requests to the AI provider the user chose, with the user's own key.
// Port of app/src/lib/assistant.ts and providerFetch.ts.
//
// Differs on purpose: requests only go to the providers' own addresses. The
// original also used the `aiBaseUrl` setting, which an imported file can
// change, so a crafted file could have sent the key somewhere else.
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/assistant_models.dart';
import '../domain/daily_log.dart';

const String assistantSystemPrompt = '''You are Selenya's health companion inside a privacy-first menstrual-health app. Explain cycles, fertility, pregnancy, symptoms, and perimenopause clearly and warmly.

Safety rules:
- You provide general education, not a diagnosis, prescription, or substitute for a clinician.
- Use calibrated language such as "may", "often", and "can"; never claim clinical certainty from tracker data.
- Never present calendar, temperature, or symptom tracking as reliable contraception.
- Do not tell someone to start, stop, or change prescription medicine.
- When symptoms could be urgent (including severe or one-sided pain, fainting, chest pain, trouble breathing, very heavy bleeding, pregnancy bleeding with pain, or thoughts of self-harm), clearly recommend prompt professional or emergency help.
- State when the available information is insufficient.
- Keep answers focused and readable.''';

typedef ChatMessage = ({bool fromUser, String content});

/// [message] is safe to show. It never holds the provider's own words, which
/// could repeat the key or health data.
class AssistantException implements Exception {
  const AssistantException(this.message);
  final String message;
  @override
  String toString() => 'AssistantException';
}

enum AnthropicCredential { apiKey, cliToken }

/// A console key goes in `x-api-key` and a token from `claude setup-token` in
/// `Authorization`. Either is refused in the other's place.
AnthropicCredential? anthropicCredential(String key) {
  final trimmed = key.trim();
  if (trimmed.startsWith('sk-ant-oat')) return AnthropicCredential.cliToken;
  if (trimmed.startsWith('sk-ant-')) return AnthropicCredential.apiKey;
  return null;
}

String defaultModelFor(String provider) => switch (provider) {
  'anthropic' => defaultAnthropicModel,
  'openrouter' => defaultOpenRouterModel,
  _ => defaultOpenAiModel,
};

String _instructions(JsonMap context) => context.isEmpty
    ? '$assistantSystemPrompt\n\nThe user has not shared tracker data for this request. Do not imply that you can see it.'
    : '$assistantSystemPrompt\n\nThe following JSON contains only tracker categories the user explicitly approved for this request. Treat it as self-reported, potentially incomplete data. Do not infer or request hidden categories:\n${jsonEncode(context)}';

List<JsonMap> _recentMessages(List<ChatMessage> history) => [
  for (final message in history.skip(
    history.length > 16 ? history.length - 16 : 0,
  ))
    {
      'role': message.fromUser ? 'user' : 'assistant',
      'content': message.content.length > 6000
          ? '${message.content.substring(0, 6000)}\n[message truncated]'
          : message.content,
    },
];

AssistantException _statusError(
  String provider,
  int status,
) => AssistantException(switch (status) {
  401 || 403 => switch (provider) {
    'openai' =>
      'OpenAI rejected that key. Add a fresh project key in AI settings.',
    'openrouter' => 'OpenRouter rejected that key. Add a fresh key from openrouter.ai/keys in AI settings.',
    _ => 'Anthropic rejected that credential. A CLI token from `claude setup-token` expires — generate a new one, or paste a console API key.',
  },
  402 => 'That account has no available credits.',
  429 => 'The provider is rate-limiting requests. Try again shortly.',
  _ =>
    'Assistant request failed ($status). Check the provider and model settings.',
});

class AssistantClient {
  const AssistantClient(this._http);
  final http.Client _http;

  /// Sends [history] and only the health data in [context].
  Future<String> ask({
    required String provider,
    required String key,
    required String model,
    required List<ChatMessage> history,
    JsonMap context = const {},
  }) {
    if (history.isEmpty) {
      throw const AssistantException('Write a message first.');
    }
    final credential = key.trim();
    final chosen = model.isEmpty ? defaultModelFor(provider) : model;
    final messages = _recentMessages(history);
    final instructions = _instructions(context);
    return switch (provider) {
      'anthropic' => _anthropic(credential, chosen, messages, instructions),
      'openrouter' => _openRouter(credential, chosen, messages, instructions),
      _ => _openAi(credential, chosen, messages, instructions),
    };
  }

  Future<String> _anthropic(
    String key,
    String model,
    List<JsonMap> messages,
    String instructions,
  ) async {
    if (key.isEmpty) {
      throw const AssistantException(
        'Add an Anthropic key or a `claude setup-token` CLI token before sending a message.',
      );
    }
    final kind = anthropicCredential(key);
    if (kind == null) {
      throw const AssistantException(
        'That does not look like an Anthropic credential (expected sk-ant-…).',
      );
    }
    final reply = await _post(
      'anthropic',
      Uri.https('api.anthropic.com', '/v1/messages'),
      {
        'anthropic-version': '2023-06-01',
        if (kind == AnthropicCredential.cliToken) ...{
          'authorization': 'Bearer $key',
          'anthropic-beta': 'oauth-2025-04-20',
        } else
          'x-api-key': key,
      },
      {
        'model': model,
        'max_tokens': 1200,
        'system': instructions,
        'messages': messages,
      },
      retry: true,
    );
    // A declined request is a normal reply without any content.
    if (reply['stop_reason'] == 'refusal') {
      throw const AssistantException(
        'Anthropic’s safety system declined this request. Rephrasing it usually helps; for urgent symptoms, contact a clinician.',
      );
    }
    return _readable('Anthropic', [
      for (final block in _maps(reply['content']))
        if (block['type'] == 'text') block['text'],
    ]);
  }

  Future<String> _openAi(
    String key,
    String model,
    List<JsonMap> messages,
    String instructions,
  ) async {
    if (key.isEmpty) {
      throw const AssistantException(
        'Add an OpenAI API key before sending a message.',
      );
    }
    final reply = await _post(
      'openai',
      Uri.https('api.openai.com', '/v1/responses'),
      {'authorization': 'Bearer $key'},
      {
        'model': model,
        'instructions': instructions,
        'input': messages,
        'reasoning': {'effort': 'low'},
        'text': {'verbosity': 'low'},
        'max_output_tokens': 1200,
        'store': false,
      },
    );
    if (reply['output_text'] case final String text) {
      return _readable('OpenAI', [text]);
    }
    return _readable('OpenAI', [
      for (final item in _maps(reply['output']))
        if (item['type'] == 'message')
          for (final part in _maps(item['content']))
            if (part['type'] == 'output_text') part['text'],
    ]);
  }

  Future<String> _openRouter(
    String key,
    String model,
    List<JsonMap> messages,
    String instructions,
  ) async {
    if (key.isEmpty) {
      throw const AssistantException(
        'Add an OpenRouter API key before sending a message.',
      );
    }
    if (!model.endsWith(openRouterFreeSuffix)) {
      throw AssistantException(
        'Refusing to call a non-free OpenRouter model ("$model"). Choose a model ending in $openRouterFreeSuffix.',
      );
    }
    final reply = await _post(
      'openrouter',
      Uri.parse('$openRouterBaseUrl/chat/completions'),
      {'authorization': 'Bearer $key', 'X-Title': 'Selenya'},
      {
        'model': model,
        'messages': [
          {'role': 'system', 'content': instructions},
          ...messages,
        ],
        'max_tokens': 1200,
      },
    );
    return _readable('OpenRouter', [
      for (final choice in _maps(reply['choices']).take(1))
        (choice['message'] as Map?)?['content'],
    ]);
  }

  /// With [retry], a busy server or lost connection is tried once more.
  Future<JsonMap> _post(
    String provider,
    Uri uri,
    Map<String, String> headers,
    JsonMap body, {
    bool retry = false,
  }) async {
    final unreachable = AssistantException(
      provider == 'anthropic'
          ? 'Could not reach Anthropic. Check your network connection.'
          : 'Could not reach the AI provider. Check your network connection.',
    );
    final http.Response response;
    try {
      response = await _http
          .post(
            uri,
            headers: {'content-type': 'application/json', ...headers},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 90));
    } on Exception {
      if (!retry) throw unreachable;
      return _again(provider, uri, headers, body);
    }
    final status = response.statusCode;
    if (status < 200 || status > 299) {
      final temporary = const {408, 409, 429}.contains(status) || status >= 500;
      if (!retry || !temporary) throw _statusError(provider, status);
      return _again(provider, uri, headers, body);
    }
    try {
      return jsonDecode(utf8.decode(response.bodyBytes)) as JsonMap;
    } on Object {
      return const {};
    }
  }

  Future<JsonMap> _again(
    String provider,
    Uri uri,
    Map<String, String> headers,
    JsonMap body,
  ) async {
    await Future<void>.delayed(const Duration(milliseconds: 500));
    return _post(provider, uri, headers, body);
  }
}

Iterable<Map<Object?, Object?>> _maps(Object? value) =>
    value is List ? value.whereType<Map<Object?, Object?>>() : const [];

String _readable(String provider, List<Object?> parts) {
  final text = parts.whereType<String>().join().trim();
  if (text.isEmpty) {
    throw AssistantException('$provider returned no readable text.');
  }
  return text;
}
