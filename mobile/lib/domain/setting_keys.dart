/// Well-known settings keys. Port of `SK` in app/src/db/schema.ts; the values
/// are stored in users' databases and exports, so they must not change.
abstract final class SK {
  static const onboarded = 'onboarded';
  static const goal = 'goal';
  static const birthYear = 'birthYear';
  static const cycleLength = 'cycleLength';
  static const pregnancyLMP = 'pregnancyLMP';
  static const pinSalt = 'pinSalt';
  static const pinHash = 'pinHash';
  static const biometricLock = 'biometricLock';

  /// Legacy only: plaintext AI keys are migrated out, then removed.
  static const aiKey = 'aiKey';
  static const aiProvider = 'aiProvider';
  static const aiModel = 'aiModel';
  static const aiBaseUrl = 'aiBaseUrl';
  static const aiConsent = 'aiConsent';

  /// 'strict' (zero data retention) or 'standard' (no-training only).
  static const aiPrivacyTier = 'aiPrivacyTier';
  static const backupEndpoint = 'backupEndpoint';

  /// Cloud backup code. The original wrote this name without listing it in SK.
  static const recoveryCode = 'recoveryCode';
  static const reminderEmail = 'reminderEmail';
  static const reminderTime = 'reminderTime';
  static const pinFailCount = 'pinFailCount';

  /// The original's end of the wait, by the phone's clock. Only read once.
  static const pinLockUntil = 'pinLockUntil';

  /// The wait after wrong PINs, as `start:seconds`. The start is the time since
  /// the phone was switched on, in milliseconds. Not in the original.
  static const pinLockWait = 'pinLockWait';
  static const supportPromptShown = 'supportPromptShown';
  static const partnerShareCode = 'partnerShareCode';
  static const partnerViewCode = 'partnerViewCode';
  static const partnerViewerMode = 'partnerViewerMode';
  static const partnerViewerLabel = 'partnerViewerLabel';
  static const partnerLastSyncedAt = 'partnerLastSyncedAt';

  /// Records of the original app that could not be read. Not in the original.
  static const legacyUnreadable = 'legacyUnreadable';

  /// The logged day for which the safety questions last opened. This phone
  /// only. Not in the original.
  static const safetyListOpenedFor = 'safetyListOpenedFor';

  /// '1' shows fertile days in spite of sterilization. Not in the original.
  static const fertileAfterSterilization = 'fertileAfterSterilization';

  /// '1' once the question about contraception on Summary was closed. This
  /// phone only. Not in the original.
  static const contraceptionQuestionClosed = 'contraceptionQuestionClosed';

  /// The dates of days that the person deleted, as a JSON list, so an import
  /// asks before it brings one back. This phone only. Not in the original.
  static const deletedDays = 'deletedDays';

  /// 'light' or 'dark'. Unset follows the phone. This phone only. Not in the
  /// original.
  static const appearance = 'appearance';

  /// 'light' or 'off'. Unset is full. This phone only. Not in the original.
  static const haptics = 'haptics';
}
