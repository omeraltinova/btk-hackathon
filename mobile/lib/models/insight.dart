import 'json.dart';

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

  final String id;
  final String userId;
  final String insightType;
  final String title;
  final String content;
  final String severity; // info | warning | critical
  final bool isDismissed;
  final String createdAt;
  final String updatedAt;
  final String? actionLabel;

  String get severityLabel {
    switch (severity) {
      case 'critical':
        return 'Öncelikli uyarı';
      case 'warning':
        return 'Dikkat';
      default:
        return 'Proaktif koç';
    }
  }

  String get severityShortLabel {
    switch (severity) {
      case 'critical':
        return 'Öncelikli';
      case 'warning':
        return 'Dikkat';
      default:
        return 'Bilgi';
    }
  }

  factory ProactiveInsight.fromJson(Map<String, dynamic> json) =>
      ProactiveInsight(
        id: asString(json['id']),
        userId: asString(json['user_id']),
        insightType: asString(json['insight_type']),
        title: asString(json['title']),
        content: asString(json['content']),
        severity: asString(json['severity'], fallback: 'info'),
        isDismissed: asBool(json['is_dismissed']),
        createdAt: asString(json['created_at']),
        updatedAt: asString(json['updated_at']),
        actionLabel: asStringOrNull(json['action_label']),
      );
}
