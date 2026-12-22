// Provider and model names. Port of app/src/lib/assistantModels.ts.

typedef AssistantModel = ({String id, String label});

const String defaultAnthropicModel = 'claude-opus-5';
const String defaultOpenAiModel = 'gpt-5.6-terra';
const String openRouterBaseUrl = 'https://openrouter.ai/api/v1';

/// The app only calls OpenRouter's zero-cost tier, whose model ids all end in
/// this. Requests check it too, so an edited setting cannot cause a charge.
const String openRouterFreeSuffix = ':free';
const List<AssistantModel> openRouterFreeModels = [
  (id: 'deepseek/deepseek-chat-v3.1:free', label: 'DeepSeek Chat v3.1 · free'),
  (id: 'meta-llama/llama-3.3-70b-instruct:free', label: 'Llama 3.3 70B · free'),
  (id: 'google/gemini-2.0-flash-exp:free', label: 'Gemini 2.0 Flash · free'),
  (
    id: 'mistralai/mistral-small-3.1-24b-instruct:free',
    label: 'Mistral Small 3.1 · free',
  ),
];
const String defaultOpenRouterModel = 'deepseek/deepseek-chat-v3.1:free';

const List<AssistantModel> anthropicModels = [
  (id: 'claude-opus-5', label: 'Claude Opus 5 · most capable'),
  (id: 'claude-sonnet-5', label: 'Claude Sonnet 5 · balanced'),
  (id: 'claude-haiku-4-5', label: 'Claude Haiku 4.5 · fastest'),
];
