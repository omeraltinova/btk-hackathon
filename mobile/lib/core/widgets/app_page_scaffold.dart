import 'package:flutter/material.dart';

import 'package:cuzdan_kocu/core/format/text_case.dart';
import 'package:cuzdan_kocu/core/theme/app_palette.dart';
import 'package:cuzdan_kocu/core/theme/theme_toggle_button.dart';
import 'package:cuzdan_kocu/core/widgets/active_profile_banner.dart';
import 'package:cuzdan_kocu/core/widgets/paper_background.dart';

/// Page chrome shared by every feature screen: paper backdrop, app bar with an
/// optional eyebrow, and safe-area aware body. Use it for both shell tabs and
/// pushed pages. As on the web header, every page shows the active-profile banner
/// under the app bar and ends its app bar with the theme toggle.
class AppPageScaffold extends StatelessWidget {
  const AppPageScaffold({
    super.key,
    required this.title,
    required this.body,
    this.eyebrow,
    this.actions,
    this.floatingActionButton,
    this.bottom,
  });

  final String title;
  final String? eyebrow;
  final Widget body;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final PreferredSizeWidget? bottom;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: eyebrow == null
            ? Text(title)
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    upperTr(eyebrow!),
                    style: textTheme.labelSmall?.copyWith(color: palette.mutedForeground),
                  ),
                  Text(title, style: textTheme.titleLarge),
                ],
              ),
        actions: <Widget>[...?actions, const ThemeToggleButton()],
        bottom: bottom,
      ),
      floatingActionButton: floatingActionButton,
      body: PaperBackground(
        child: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const ActiveProfileBanner(),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );
  }
}
