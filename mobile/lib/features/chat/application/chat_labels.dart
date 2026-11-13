import 'package:cuzdan_kocu/core/format/money.dart';
import 'package:cuzdan_kocu/core/models/json_readers.dart';

const String _zeroAmount = '0,00 ₺';
const String _defaultDays = '30';

/// Short Turkish label for a tool's input, as the web's tool trace shows it.
String describeChatToolInput(JsonMap input) {
  if (input.containsKey('chart_type')) {
    final Object? chartType = input['chart_type'];
    final String kind = switch (chartType) {
      'pie' => 'Pasta grafik',
      'monthly' => 'Aylık trend',
      _ => 'Çubuk grafik',
    };
    return '$kind / son ${_days(input)} gün';
  }
  if (input.containsKey('category') || input.containsKey('days')) {
    final Object? category = input['category'];
    final String name = category is String ? category : 'Tüm kategoriler';
    return '$name / son ${_days(input)} gün';
  }
  if (input.containsKey('only_active')) return 'Aktif kayıtlar';
  if (input.containsKey('status')) {
    return input['status'] == 'all' ? 'Tüm hedefler' : 'Aktif hedefler';
  }
  if (input.containsKey('filename')) return '${input['filename']}';
  if (input.containsKey('concept')) return '${input['concept']}';
  if (input.containsKey('scenario')) return 'Senaryo simülasyonu';
  return 'Güvenli oturum kapsamı';
}

/// Short Turkish summary of a tool result, as the web's tool trace shows it.
String describeChatToolResult(String toolName, JsonMap result) {
  if (toolName == 'get_spending') {
    final String total = _text(result, 'total_amount_formatted', _zeroAmount);
    return '$total / ${_count(result, 'transaction_count')} işlem';
  }
  if (toolName == 'get_subscriptions') {
    final String net = _firstText(result, const <String>[
      'monthly_net_total_formatted',
      'monthly_total_formatted',
    ], _zeroAmount);
    final String income = _text(result, 'monthly_income_total_formatted', _zeroAmount);
    final String expense = _text(result, 'monthly_expense_total_formatted', _zeroAmount);
    return '$net net / gelir $income / gider $expense / ${_count(result, 'count')} kayıt';
  }
  if (toolName == 'analyze_receipt') {
    final String merchant = _text(result, 'merchant', 'Fiş');
    final String amount = _text(result, 'amount', '');
    if (amount.isEmpty) return merchant;
    final int kurus = Money.parseInput(amount) ?? Money.fromApi(amount);
    return '$merchant / ${Money.formatKurus(kurus)}';
  }
  if (toolName == 'explain_concept') return 'Çocuk dostu açıklama';
  if (toolName == 'simulate_scenario') return 'Simülasyon hazır';
  if (toolName == 'visualize_spending') {
    final String total = _text(result, 'total_amount_formatted', _zeroAmount);
    return 'Grafik hazır / $total';
  }
  if (toolName == 'get_saving_goals' || toolName == 'visualize_saving_goals') {
    final String count = _count(result, 'count');
    return toolName == 'visualize_saving_goals'
        ? 'Hedef grafiği hazır / $count hedef'
        : '$count hedef';
  }
  if (toolName == 'get_user_memory') return '${_count(result, 'count')} hafıza kaydı';
  if (toolName == 'illustrate_concept') {
    return result['image_url'] is String ? 'Görsel hazır' : 'Görsel hazırlanamadı';
  }
  if (toolName == 'generate_monthly_report') {
    return result['download_url'] is String ? 'Rapor hazır' : 'Rapor oluşturulamadı';
  }
  return 'Sonuç alındı';
}

/// The approval card's detail line: `key: value` pairs joined with " · ".
/// The `message` key and empty values are skipped, as on the web.
String chatApprovalInputText(JsonMap input) {
  final parts = <String>[];
  for (final entry in input.entries) {
    final Object? value = entry.value;
    if (value == null || entry.key == 'message') continue;
    if (value is String || value is num || value is bool) {
      parts.add('${entry.key}: $value');
    } else if (value is List<dynamic>) {
      parts.add('${entry.key}: ${value.join(', ')}');
    }
  }
  return parts.join(' · ');
}

String _days(JsonMap input) {
  final Object? days = input['days'];
  return days is num ? _numberText(days) : _defaultDays;
}

String _text(JsonMap json, String key, String fallback) {
  final Object? value = json[key];
  return value is String ? value : fallback;
}

String _firstText(JsonMap json, List<String> keys, String fallback) {
  for (final key in keys) {
    final Object? value = json[key];
    if (value is String) return value;
  }
  return fallback;
}

String _count(JsonMap json, String key) {
  final Object? value = json[key];
  return value is num ? _numberText(value) : '0';
}

String _numberText(num value) =>
    value == value.roundToDouble() ? value.toInt().toString() : value.toString();
