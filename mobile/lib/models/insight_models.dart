/// Proactive insight model returned by `/api/insights`.
class ProactiveInsightModel {
  const ProactiveInsightModel({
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

  final String id;
  final String userId;
  final String insightType;
  final String title;
  final String content;
  final String severity; // 'info' | 'warning' | 'critical'
  final String? actionLabel;
  final bool isDismissed;
  final String createdAt;
  final String updatedAt;

  String get severityLabelTR => switch (severity) {
    'warning' => 'Dikkat',
    'critical' => 'Öncelikli',
    _ => 'Bilgi',
  };

  String get bannerLabelTR => switch (severity) {
    'warning' => 'Dikkat',
    'critical' => 'Öncelikli uyarı',
    _ => 'Proaktif koç',
  };

  factory ProactiveInsightModel.fromJson(Map<String, dynamic> json) {
    return ProactiveInsightModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      insightType: json['insight_type'] as String,
      title: json['title'] as String,
      content: json['content'] as String,
      severity: (json['severity'] as String?) ?? 'info',
      actionLabel: json['action_label'] as String?,
      isDismissed: (json['is_dismissed'] as bool?) ?? false,
      createdAt: json['created_at'] as String,
      updatedAt: json['updated_at'] as String,
    );
  }
}
