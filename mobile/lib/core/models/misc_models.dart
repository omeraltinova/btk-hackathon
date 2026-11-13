import 'json_readers.dart';

/// `info`, `warning` or `critical`.
class ProactiveInsight {
  const ProactiveInsight({
    required this.id,
    required this.userId,
    required this.insightType,
    required this.title,
    required this.content,
    required this.severity,
    required this.isDismissed,
    required this.createdAt,
    required this.updatedAt,
    this.actionLabel,
  });

  factory ProactiveInsight.fromJson(JsonMap json) => ProactiveInsight(
    id: readString(json, 'id'),
    userId: readString(json, 'user_id'),
    insightType: readString(json, 'insight_type'),
    title: readString(json, 'title'),
    content: readString(json, 'content'),
    severity: readString(json, 'severity', 'info'),
    actionLabel: readStringOrNull(json, 'action_label'),
    isDismissed: readBool(json, 'is_dismissed'),
    createdAt: readDateTime(json, 'created_at'),
    updatedAt: readDateTime(json, 'updated_at'),
  );

  final String id;
  final String userId;
  final String insightType;
  final String title;
  final String content;
  final String severity;
  final String? actionLabel;
  final bool isDismissed;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// One `agent_memory` row (`GET /api/memory`).
class MemoryEntry {
  const MemoryEntry({
    required this.key,
    required this.value,
    required this.createdAt,
    required this.updatedAt,
  });

  factory MemoryEntry.fromJson(JsonMap json) => MemoryEntry(
    key: readString(json, 'key'),
    value: readJsonMap(json, 'value'),
    createdAt: readDateTime(json, 'created_at'),
    updatedAt: readDateTime(json, 'updated_at'),
  );

  final String key;
  final JsonMap value;
  final DateTime createdAt;
  final DateTime updatedAt;
}

/// Response of `POST /api/voice/session`.
/// Realtime mode carries a short-lived token for Gemini Live; cascade mode means
/// the device must run STT -> chat -> TTS itself.
class VoiceSessionResponse {
  const VoiceSessionResponse({
    required this.provider,
    required this.mode,
    this.model,
    this.voiceName,
    this.ephemeralToken,
    this.expiresAt,
  });

  factory VoiceSessionResponse.fromJson(JsonMap json) => VoiceSessionResponse(
    provider: readString(json, 'provider'),
    mode: readString(json, 'mode', 'cascade'),
    model: readStringOrNull(json, 'model'),
    voiceName: readStringOrNull(json, 'voice_name'),
    ephemeralToken: readStringOrNull(json, 'ephemeral_token'),
    expiresAt: readStringOrNull(json, 'expires_at'),
  );

  final String provider;

  /// `realtime` or `cascade`.
  final String mode;
  final String? model;
  final String? voiceName;
  final String? ephemeralToken;
  final String? expiresAt;

  bool get isRealtime => mode == 'realtime' && ephemeralToken != null;
}
