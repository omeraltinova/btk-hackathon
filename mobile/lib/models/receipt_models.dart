/// Receipt OCR candidate and extracted line-item models.
class ReceiptItemModel {
  const ReceiptItemModel({required this.name, this.quantity, this.amount});

  final String name;
  final String? quantity;
  final String? amount;

  factory ReceiptItemModel.fromJson(Map<String, dynamic> json) {
    return ReceiptItemModel(
      name: json['name'] as String,
      quantity: json['quantity']?.toString(),
      amount: json['amount']?.toString(),
    );
  }
}

class ReceiptCandidateModel {
  const ReceiptCandidateModel({
    required this.amount,
    required this.occurredAt,
    required this.description,
    required this.receiptImageUrl,
    required this.rawOcrData,
    required this.items,
    required this.confidence,
    this.merchant,
    this.categoryId,
    this.categoryName,
  });

  final String? merchant;
  final String amount;
  final String occurredAt;
  final String? categoryId;
  final String? categoryName;
  final String description;
  final String receiptImageUrl;
  final Map<String, dynamic> rawOcrData;
  final List<ReceiptItemModel> items;
  final String confidence;

  int get confidencePercent {
    final parsed = double.tryParse(confidence.replaceAll(',', '.')) ?? 0;
    if (!parsed.isFinite) return 0;
    return (parsed * 100).round().clamp(0, 100);
  }

  factory ReceiptCandidateModel.fromJson(Map<String, dynamic> json) {
    return ReceiptCandidateModel(
      merchant: json['merchant'] as String?,
      amount: json['amount'].toString(),
      occurredAt: json['occurred_at'] as String,
      categoryId: json['category_id'] as String?,
      categoryName: json['category_name'] as String?,
      description: (json['description'] as String?) ?? '',
      receiptImageUrl: (json['receipt_image_url'] as String?) ?? '',
      rawOcrData: json['raw_ocr_data'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(
              json['raw_ocr_data'] as Map<String, dynamic>,
            )
          : <String, dynamic>{},
      items: (json['items'] as List<dynamic>? ?? const [])
          .map((e) => ReceiptItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      confidence: (json['confidence'] ?? '0').toString(),
    );
  }
}
