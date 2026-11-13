import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/money.dart';

/// Renders money as `1.250,50 ₺` with tabular figures so columns line up.
/// Use [MoneyText.api] for API strings and [MoneyText.kurus] for computed totals.
class MoneyText extends StatelessWidget {
  const MoneyText.api(
    String amount, {
    super.key,
    this.style,
    this.signed = false,
    this.textAlign,
    this.maxLines,
  }) : _apiAmount = amount,
       _kurus = null;

  const MoneyText.kurus(
    int kurus, {
    super.key,
    this.style,
    this.signed = false,
    this.textAlign,
    this.maxLines,
  }) : _apiAmount = null,
       _kurus = kurus;

  final String? _apiAmount;
  final int? _kurus;
  final TextStyle? style;
  final bool signed;
  final TextAlign? textAlign;
  final int? maxLines;

  String get text => _kurus != null
      ? Money.formatKurus(_kurus, signed: signed)
      : Money.formatApi(_apiAmount ?? '0', signed: signed);

  @override
  Widget build(BuildContext context) {
    final base = style ?? Theme.of(context).textTheme.titleLarge;
    return Text(
      text,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: maxLines == null ? null : TextOverflow.ellipsis,
      style: base?.copyWith(fontFeatures: const <FontFeature>[FontFeature.tabularFigures()]),
    );
  }
}
