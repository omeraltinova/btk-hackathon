import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/theme/app_palette.dart';

const String _loadFailure = 'Görsel yüklenemedi.';

/// A concept image from a stream event or a stored attachment, captioned with its
/// alt text. Loading and failure states keep the bubble layout stable.
class ChatImageCard extends StatelessWidget {
  const ChatImageCard({super.key, required this.imageUrl, required this.altText});

  final String imageUrl;
  final String altText;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final radius = BorderRadius.circular(palette.radiusLarge);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: radius,
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Image.network(
              imageUrl,
              width: double.infinity,
              fit: BoxFit.cover,
              semanticLabel: altText,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return const SizedBox(
                  height: 180,
                  child: Center(child: CircularProgressIndicator()),
                );
              },
              errorBuilder: (context, error, stackTrace) => SizedBox(
                height: 120,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.image_not_supported_outlined, color: palette.mutedForeground),
                      const SizedBox(height: 6),
                      Text(_loadFailure, style: textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            ),
            if (altText.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Text(altText, style: textTheme.bodySmall),
              ),
          ],
        ),
      ),
    );
  }
}
