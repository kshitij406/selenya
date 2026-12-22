// Deterministic guardrail that runs before any model or network request.
// Port of app/src/lib/assistantSafety.ts.

class AssistantSafetyIntercept {
  const AssistantSafetyIntercept(this.category, this.response);

  /// immediate-danger | urgent-physical | urgent-pregnancy
  final String category;
  final String response;

  Map<String, Object?> toJson() => {'category': category, 'response': response};
}

final _selfHarm = RegExp(
  r'\b(kill myself|end my life|want to die|hurt myself|harm myself|suicidal)\b',
);
final _pregnant = RegExp(r'\b(pregnan|positive pregnancy|missed period)\w*');
final _bleeding = RegExp(r'\b(bleed|bleeding|spotting)\b');
final _painAfter = RegExp(
  r'\b(severe|unbearable|worst|one[- ]sided|sharp)\b.{0,35}\b(pain|cramp)',
);
final _painBefore = RegExp(
  r'\b(pain|cramp)\b.{0,35}\b(severe|unbearable|worst|one[- ]sided|sharp)\b',
);
final _physical = RegExp(
  r"\b(chest pain|cannot breathe|can'?t breathe|trouble breathing|passed out|fainted)\b",
);
final _soaking = RegExp(
  r'\bsoak(?:ing|ed)?\b.{0,30}\b(pad|tampon)\b.{0,30}\b(hour|60 minutes)\b',
);

/// Deliberately narrow: a match sends a conservative care message; no match
/// never means a symptom is safe.
AssistantSafetyIntercept? screenAssistantUrgency(String message) {
  final text = message.toLowerCase();
  if (_selfHarm.hasMatch(text)) {
    return const AssistantSafetyIntercept(
      'immediate-danger',
      'I’m really sorry you’re dealing with this. Selenya is not an emergency service. If you might act on these thoughts or are in immediate danger, contact your local emergency services now or go to the nearest emergency department. If you can, stay with someone you trust and tell them directly what is happening.',
    );
  }
  if (_pregnant.hasMatch(text) &&
      (_bleeding.hasMatch(text) ||
          _painAfter.hasMatch(text) ||
          _painBefore.hasMatch(text))) {
    return const AssistantSafetyIntercept(
      'urgent-pregnancy',
      'Bleeding or significant pain during a possible pregnancy needs prompt professional assessment, especially with one-sided pain, shoulder pain, dizziness, or fainting. Contact your obstetric clinician or urgent care now; use local emergency services if symptoms are severe or you feel faint. Do not wait for an app response.',
    );
  }
  if (_physical.hasMatch(text) || _soaking.hasMatch(text)) {
    return const AssistantSafetyIntercept(
      'urgent-physical',
      'Those symptoms can require urgent in-person care. Contact local emergency services or go to the nearest emergency department now, especially if symptoms are ongoing, worsening, or accompanied by faintness. Do not rely on Selenya to assess an emergency.',
    );
  }
  return null;
}
