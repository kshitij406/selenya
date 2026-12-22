// Port of app/src/lib/assistant.test.ts.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:selenya/data/assistant_client.dart';
import 'package:selenya/domain/assistant_models.dart';
import 'package:selenya/domain/daily_log.dart';

const List<ChatMessage> _history = [
  (fromUser: true, content: 'Why might cycle length vary?'),
];
const _sent = [
  {'role': 'user', 'content': 'Why might cycle length vary?'},
];

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json'},
);
http.Response _anthropic(String text) => _json({
  'content': [
    {'type': 'text', 'text': text},
  ],
  'stop_reason': 'end_turn',
});

void main() {
  late List<http.Request> requests;
  late http.Response Function() reply;
  setUp(() => requests = []);

  Future<String> ask(
    String provider,
    String key, {
    String? model,
    JsonMap context = const {},
    List<ChatMessage> history = _history,
  }) async =>
      AssistantClient(
        MockClient((request) async {
          requests.add(request);
          return reply();
        }),
      ).ask(
        provider: provider,
        key: key,
        model: model ?? defaultModelFor(provider),
        history: history,
        context: context,
      );
  JsonMap body() => jsonDecode(requests.last.body) as JsonMap;
  Matcher fails(String message) => throwsA(
    isA<AssistantException>().having(
      (error) => error.message,
      'message',
      contains(message),
    ),
  );

  test('tells the two Anthropic credentials apart', () {
    expect(anthropicCredential('sk-ant-api03-abc'), AnthropicCredential.apiKey);
    expect(
      anthropicCredential('sk-ant-oat01-abc'),
      AnthropicCredential.cliToken,
    );
    expect(anthropicCredential('sk-proj-abc'), isNull);
    expect(anthropicCredential(''), isNull);
  });

  test('Anthropic: a console key goes in x-api-key', () async {
    reply = () => _anthropic('Cycles can vary — for several reasons.');
    final text = await ask(
      'anthropic',
      ' sk-ant-api03-key ',
      context: {
        'cycle': {'cycleDay': 12},
      },
    );
    expect(text, 'Cycles can vary — for several reasons.');
    final request = requests.single;
    expect('${request.url}', 'https://api.anthropic.com/v1/messages');
    expect(request.headers['x-api-key'], 'sk-ant-api03-key');
    expect(request.headers['authorization'], isNull);
    expect(request.headers['anthropic-version'], '2023-06-01');
    expect(body()['model'], defaultAnthropicModel);
    expect(body()['system'], contains('"cycle":{"cycleDay":12}'));
    expect(body()['messages'], _sent);
  });

  test('Anthropic: a CLI token is a bearer token', () async {
    reply = () => _anthropic('An answer.');
    await ask('anthropic', 'sk-ant-oat01-token');
    final headers = requests.single.headers;
    expect(headers['authorization'], 'Bearer sk-ant-oat01-token');
    expect(headers['x-api-key'], isNull);
    expect(headers['anthropic-beta'], contains('oauth-2025-04-20'));
  });

  test('without approved data the request says so and holds none', () async {
    reply = () => _anthropic('A general answer.');
    await ask('anthropic', 'sk-ant-api03-key');
    expect(body()['system'], contains('has not shared tracker data'));
    expect(requests.single.body, isNot(contains('cycleDay')));
    expect(requests.single.body, isNot(contains('periodStarts')));
  });

  test('Anthropic: a refusal is explained', () {
    reply = () => _json({'content': <Object>[], 'stop_reason': 'refusal'});
    expect(ask('anthropic', 'sk-ant-api03-key'), fails('safety system'));
  });

  test('Anthropic: a rejected token mentions that it expires', () {
    reply = () => _json({'type': 'error'}, 401);
    expect(ask('anthropic', 'sk-ant-oat01-t'), fails('claude setup-token'));
  });

  test('Anthropic: other keys are refused before any request', () async {
    await expectLater(
      ask('anthropic', 'sk-proj-openai'),
      fails('does not look like an Anthropic credential'),
    );
    expect(requests, isEmpty);
  });

  test('Anthropic: a busy server is tried once more', () async {
    reply = () =>
        requests.length == 1 ? _json({}, 529) : _anthropic('Second try.');
    expect(await ask('anthropic', 'sk-ant-api03-key'), 'Second try.');
    reply = () => _json({}, 500);
    await expectLater(ask('anthropic', 'sk-ant-api03-key'), fails('(500)'));
    expect(requests, hasLength(4));
  });

  test('OpenAI: asks for no storage on the server', () async {
    reply = () => _json({
      'output': [
        {
          'type': 'message',
          'content': [
            {'type': 'output_text', 'text': 'Several reasons.'},
          ],
        },
      ],
    });
    final text = await ask(
      'openai',
      'test-key',
      context: {
        'cycle': {'cycleDay': 12},
      },
    );
    expect(text, 'Several reasons.');
    expect('${requests.single.url}', 'https://api.openai.com/v1/responses');
    expect(requests.single.headers['authorization'], 'Bearer test-key');
    expect(body()['store'], false);
    expect(body()['input'], _sent);
    expect(body()['instructions'], contains('"cycle":{"cycleDay":12}'));
  });

  test('errors never repeat what the provider answered', () async {
    reply = () => http.Response('echoed test-key and tracker text', 500);
    await expectLater(
      ask('openai', 'test-key'),
      throwsA(
        isA<AssistantException>().having(
          (error) => '${error.message} $error',
          'text',
          allOf(
            contains(
              'Assistant request failed (500). Check the provider and model settings.',
            ),
            isNot(contains('test-key')),
          ),
        ),
      ),
    );
  });

  test('OpenRouter: uses the free default model', () async {
    reply = () => _json({
      'choices': [
        {
          'message': {'content': 'A general answer.'},
        },
      ],
    });
    expect(await ask('openrouter', 'sk-or-v1-key'), 'A general answer.');
    expect(
      '${requests.single.url}',
      'https://openrouter.ai/api/v1/chat/completions',
    );
    expect(body()['model'], endsWith(':free'));
  });

  test('OpenRouter: a paid model is refused before any request', () async {
    await expectLater(
      ask('openrouter', 'sk-or-v1-key', model: 'openai/gpt-5'),
      fails('non-free OpenRouter model'),
    );
    expect(requests, isEmpty);
  });

  test('only recent messages are sent, and long ones are cut', () async {
    reply = () => _anthropic('Ok.');
    await ask(
      'anthropic',
      'sk-ant-api03-key',
      history: [
        for (var i = 0; i < 20; i++) (fromUser: i.isEven, content: 'm$i'),
        (fromUser: true, content: 'x' * 7000),
      ],
    );
    final messages = body()['messages'] as List;
    expect(messages, hasLength(16));
    expect((messages.last as Map)['content'], endsWith('[message truncated]'));
  });

  test('a lost connection gives a plain message', () {
    reply = () => throw http.ClientException('test-key at host');
    expect(ask('openai', 'test-key'), fails('Check your network connection.'));
  });
}
