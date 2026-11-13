import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../widgets/ledger_widgets.dart';
import 'account_screen.dart';
import 'chat_screen.dart';
import 'dashboard_screen.dart';
import 'family_screen.dart';
import 'goals_screen.dart';
import 'income_expense_screen.dart';
import 'learn_screen.dart';
import 'transactions_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tourStep = 0;
  ProactiveInsight? _lastDismissedInsight;

  static const _tourSteps = <({String title, String description, AppTab tab})>[
    (
      title: '1. Finans Defteriniz',
      description:
          'Bu ayki gelir, gider, kalan bütçe ve kategori zarflarınızı tek bakışta takip edin.',
      tab: AppTab.dashboard,
    ),
    (
      title: '2. İşlemler & Fiş Okuma',
      description:
          'Tek seferlik ya da tekrarlayan gelir-gider ekleyin; kamera veya galeriden fiş okutarak saniyeler içinde kaydedin.',
      tab: AppTab.transactions,
    ),
    (
      title: '3. Zarflar & Akıllı Hedefler',
      description:
          'Zarf bütçesiyle kategori limitleri belirleyin, birikim ve gider azaltma hedeflerinizi takip edin.',
      tab: AppTab.goals,
    ),
    (
      title: '4. Proaktif Yapay Zekâ Koçu',
      description:
          'Finans Okulu dersleriyle öğrenin, Cüzdan Koçu ile yazılı veya sesli konuşarak kişisel analiz ve rapor alın.',
      tab: AppTab.chat,
    ),
  ];

  String _tabTitle(AppTab tab, bool isKid) {
    switch (tab) {
      case AppTab.dashboard:
        return isKid ? 'Cüzdanım' : 'Genel Bakış';
      case AppTab.transactions:
        return isKid ? 'Hareketler' : 'İşlemler & Fiş';
      case AppTab.incomeExpense:
        return 'Gelir / Gider Analizi';
      case AppTab.goals:
      case AppTab.envelopes:
        return isKid ? 'Hedefim' : 'Hedefler & Zarflar';
      case AppTab.learn:
        return isKid ? 'Öğren' : 'Finans Okulu';
      case AppTab.family:
        return 'Aile Modu';
      case AppTab.chat:
      case AppTab.chatHistory:
        return isKid ? 'Koç' : 'Koç Sohbeti';
      case AppTab.account:
      case AppTab.memory:
        return isKid ? 'Profilim' : 'Hesabım';
    }
  }

  Widget _buildBody(AppTab tab) {
    switch (tab) {
      case AppTab.dashboard:
        return const DashboardScreen();
      case AppTab.transactions:
        return const TransactionsScreen();
      case AppTab.incomeExpense:
        return const IncomeExpenseScreen();
      case AppTab.goals:
      case AppTab.envelopes:
        return const GoalsScreen();
      case AppTab.learn:
        return const LearnScreen();
      case AppTab.family:
        return const FamilyScreen();
      case AppTab.chat:
      case AppTab.chatHistory:
        return const ChatScreen();
      case AppTab.account:
      case AppTab.memory:
        return const AccountScreen();
    }
  }

  void _openNotificationsSheet(BuildContext context, AppState state) {
    state.markAllInsightsRead();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerPalette.of(context).card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (ctx, scrollCtrl) {
            final s = AppStateScope.of(ctx);
            final palette = LedgerPalette.of(ctx);
            final items = s.insights;

            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const SectionEyebrow('Proaktif bildirimler'),
                          Text(
                            'Koç notları (${items.length})',
                            style: Theme.of(ctx).textTheme.titleLarge,
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: () {
                          s.markAllInsightsRead();
                          Navigator.of(ctx).pop();
                        },
                        child: const Text('Kapat'),
                      ),
                    ],
                  ),
                  if (_lastDismissedInsight != null) ...<Widget>[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: palette.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: palette.accent),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '“${_lastDismissedInsight!.title}” gizlendi.',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              final target = _lastDismissedInsight;
                              if (target != null) {
                                s.undoDismissInsight(target);
                                setSheetState(
                                  () => _lastDismissedInsight = null,
                                );
                              }
                            },
                            child: const Text('Geri al'),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(height: 20),
                  Expanded(
                    child: items.isEmpty
                        ? Center(
                            child: Text(
                              'Şu an yeni bir koç uyarısı bulunmuyor.',
                              style: TextStyle(color: palette.mutedForeground),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollCtrl,
                            itemCount: items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (ctx, idx) {
                              final item = items[idx];
                              final badgeColor = switch (item.severity) {
                                InsightSeverity.critical => palette.destructive,
                                InsightSeverity.warning =>
                                  palette.accentForeground,
                                InsightSeverity.info => palette.primary,
                              };
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: palette.muted.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: palette.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: <Widget>[
                                        StampLabel(
                                          text: item.severity.labelTR,
                                          color: badgeColor,
                                        ),
                                        Text(
                                          formatDateTR(item.createdAt),
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: palette.mutedForeground,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      item.title,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      item.content,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: palette.mutedForeground,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      children: <Widget>[
                                        TextButton.icon(
                                          onPressed: () {
                                            Navigator.of(ctx).pop();
                                            s.handoffToCoach(
                                              message:
                                                  '${item.title}: ${item.content} — Bu konuda ne yapmalıyım?',
                                              source: 'notification',
                                              title: item.title,
                                            );
                                          },
                                          icon: const Icon(
                                            Icons.chat_bubble_outline,
                                            size: 15,
                                          ),
                                          label: const Text('Koçla konuş'),
                                        ),
                                        const Spacer(),
                                        TextButton(
                                          onPressed: () {
                                            setSheetState(
                                              () => _lastDismissedInsight = item,
                                            );
                                            s.dismissInsightWithUndo(
                                              item,
                                              onServerError: () {},
                                            );
                                          },
                                          child: Text(
                                            'Gizle',
                                            style: TextStyle(
                                              color: palette.mutedForeground,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _openMoreTabsSheet(BuildContext context, AppState state) {
    final palette = LedgerPalette.of(context);
    final isParent = state.isParent;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const SectionEyebrow('Tüm defter bölümleri'),
              const SizedBox(height: 10),
              if (!state.isKid)
                ListTile(
                  leading: const Icon(Icons.pie_chart_outline),
                  title: const Text('Gelir / Gider Analizi'),
                  subtitle: const Text(
                    'Kategori dağılımı, aylık trend ve zam analizi',
                  ),
                  selected: state.currentTab == AppTab.incomeExpense,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    state.navigateTo(AppTab.incomeExpense);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.school_outlined),
                title: Text(state.isKid ? 'Öğren' : 'Finans Okulu'),
                subtitle: const Text(
                  'Haftalık yarışma, mikro dersler ve görsel anlatım',
                ),
                selected: state.currentTab == AppTab.learn,
                onTap: () {
                  Navigator.of(ctx).pop();
                  state.navigateTo(AppTab.learn);
                },
              ),
              if (isParent && !state.isKid)
                ListTile(
                  leading: const Icon(Icons.family_restroom_outlined),
                  title: const Text('Aile Modu'),
                  subtitle: const Text(
                    'Hane halkı özeti ve çocuk profili geçişi',
                  ),
                  selected: state.currentTab == AppTab.family,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    state.navigateTo(AppTab.family);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.person_outline),
                title:
                    Text(state.isKid ? 'Profilim' : 'Hesabım & Koç Hafızası'),
                subtitle: const Text(
                  'Profil ayarları, ZIP dışa aktarma ve şeffaf AI hafızası',
                ),
                selected: state.currentTab == AppTab.account,
                onTap: () {
                  Navigator.of(ctx).pop();
                  state.navigateTo(AppTab.account);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final palette = LedgerPalette.of(context);
    final isKid = state.isKid;
    final unreadCount = state.unseenInsightCount;
    final showTour = !state.onboardingCompleted && !isKid;
    final isDark = state.themeMode == ThemeMode.dark;
    final isChildView = state.activeProfile != null;

    return Stack(
      children: <Widget>[
        Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: Row(
              children: <Widget>[
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            'CÜZDAN KOÇU',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 10,
                              letterSpacing: 1.2,
                              fontWeight: FontWeight.w800,
                              color: palette.primary,
                            ),
                          ),
                          if (isKid) ...<Widget>[
                            const SizedBox(width: 6),
                            StampLabel(
                              text: 'Çocuk Modu',
                              color: palette.accentForeground,
                            ),
                          ],
                        ],
                      ),
                      Text(
                        _tabTitle(state.currentTab, isKid),
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              // Notification Bell
              IconButton(
                tooltip: 'Koç notları',
                onPressed: () => _openNotificationsSheet(context, state),
                icon: Badge(
                  isLabelVisible: unreadCount > 0,
                  label: Text('$unreadCount'),
                  backgroundColor: palette.destructive,
                  child: const Icon(Icons.notifications_outlined),
                ),
              ),
              // Theme toggle
              IconButton(
                tooltip: isDark ? 'Açık tema' : 'Koyu tema',
                onPressed: state.toggleTheme,
                icon: Icon(
                  isDark
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined,
                ),
              ),
              const SizedBox(width: 4),
            ],
          ),
          drawer: _buildDrawer(context, state, palette),
          body: Column(
            children: <Widget>[
              if (isChildView && state.effectiveUser != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: palette.accent.withValues(alpha: 0.18),
                    border: Border(bottom: BorderSide(color: palette.accent)),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.child_care,
                        size: 18,
                        color: palette.accentForeground,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Aile profili: ${state.effectiveUser!.name}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: state.clearChildProfileSwitch,
                        icon: const Icon(Icons.undo, size: 14),
                        label: const Text(
                          'Dön',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              if (state.isLoadingData)
                LinearProgressIndicator(
                  minHeight: 2,
                  color: palette.primary,
                  backgroundColor: palette.muted,
                ),
              Expanded(child: _buildBody(state.currentTab)),
            ],
          ),
          bottomNavigationBar: _buildBottomBar(context, state, palette),
        ),

        // 4-step Onboarding Tour Modal
        if (showTour) _buildOnboardingOverlay(context, state, palette),
      ],
    );
  }

  Widget _buildBottomBar(
    BuildContext context,
    AppState state,
    LedgerPalette palette,
  ) {
    final isKid = state.isKid;
    if (isKid) {
      final kidTabs = <AppTab>[
        AppTab.dashboard,
        AppTab.transactions,
        AppTab.goals,
        AppTab.learn,
        AppTab.chat,
      ];
      final currentIndex = kidTabs.indexOf(state.currentTab);
      return NavigationBar(
        backgroundColor: palette.card,
        indicatorColor: palette.primary.withValues(alpha: 0.16),
        selectedIndex: currentIndex >= 0 ? currentIndex : 0,
        onDestinationSelected: (idx) => state.navigateTo(kidTabs[idx]),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Cüzdanım',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Hareketler',
          ),
          NavigationDestination(
            icon: Icon(Icons.savings_outlined),
            selectedIcon: Icon(Icons.savings),
            label: 'Hedefim',
          ),
          NavigationDestination(
            icon: Icon(Icons.school_outlined),
            selectedIcon: Icon(Icons.school),
            label: 'Öğren',
          ),
          NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy),
            label: 'Koç',
          ),
        ],
      );
    }

    // Adult Mode bottom navigation:
    // 0: Özet, 1: İşlemler, 2: Hedefler, 3: Koç, 4: Diğer (Analiz / Okul / Aile / Hesap)
    final primaryTabs = <AppTab>[
      AppTab.dashboard,
      AppTab.transactions,
      AppTab.goals,
      AppTab.chat,
    ];
    final idx = primaryTabs.indexOf(state.currentTab);
    final selectedIndex = idx >= 0 ? idx : 4;

    return NavigationBar(
      backgroundColor: palette.card,
      indicatorColor: palette.primary.withValues(alpha: 0.16),
      selectedIndex: selectedIndex,
      onDestinationSelected: (i) {
        if (i < 4) {
          state.navigateTo(primaryTabs[i]);
        } else {
          _openMoreTabsSheet(context, state);
        }
      },
      destinations: const <NavigationDestination>[
        NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard),
          label: 'Özet',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long),
          label: 'İşlemler',
        ),
        NavigationDestination(
          icon: Icon(Icons.flag_outlined),
          selectedIcon: Icon(Icons.flag),
          label: 'Hedefler',
        ),
        NavigationDestination(
          icon: Icon(Icons.chat_outlined),
          selectedIcon: Icon(Icons.chat),
          label: 'Koç',
        ),
        NavigationDestination(
          icon: Icon(Icons.menu_book_outlined),
          selectedIcon: Icon(Icons.menu_book),
          label: 'Diğer',
        ),
      ],
    );
  }

  Widget _buildDrawer(
    BuildContext context,
    AppState state,
    LedgerPalette palette,
  ) {
    final user = state.effectiveUser;
    final isKid = state.isKid;
    final isParent = state.isParent;
    final isChildView = state.activeProfile != null;

    return Drawer(
      backgroundColor: palette.card,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.muted.withValues(alpha: 0.5),
                border: Border(bottom: BorderSide(color: palette.border)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const SectionEyebrow('Cüzdan Koçu · Aile Defteri'),
                  const SizedBox(height: 6),
                  Text(
                    user?.name ?? '',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (user?.email != null)
                    Text(
                      user!.email,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.mutedForeground,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      StampLabel(
                        text: isKid ? 'Çocuk Modu (Lite)' : 'Tam Defter Modu',
                        color: isKid
                            ? palette.accentForeground
                            : palette.primary,
                      ),
                      if (isChildView)
                        StampLabel(
                          text: 'Çocuk Profili Aktif',
                          color: palette.primary,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: <Widget>[
                  _DrawerNavTile(
                    icon: Icons.dashboard_outlined,
                    label: isKid ? 'Cüzdanım' : 'Genel Bakış',
                    selected: state.currentTab == AppTab.dashboard,
                    onTap: () {
                      Navigator.of(context).pop();
                      state.navigateTo(AppTab.dashboard);
                    },
                  ),
                  _DrawerNavTile(
                    icon: Icons.receipt_long_outlined,
                    label: isKid ? 'Hareketler' : 'İşlemler & Fiş Okuma',
                    selected: state.currentTab == AppTab.transactions,
                    onTap: () {
                      Navigator.of(context).pop();
                      state.navigateTo(AppTab.transactions);
                    },
                  ),
                  if (!isKid)
                    _DrawerNavTile(
                      icon: Icons.pie_chart_outline,
                      label: 'Gelir / Gider Analizi',
                      selected: state.currentTab == AppTab.incomeExpense,
                      onTap: () {
                        Navigator.of(context).pop();
                        state.navigateTo(AppTab.incomeExpense);
                      },
                    ),
                  _DrawerNavTile(
                    icon: Icons.flag_outlined,
                    label: isKid ? 'Hedefim' : 'Hedefler & Zarflar',
                    selected: state.currentTab == AppTab.goals ||
                        state.currentTab == AppTab.envelopes,
                    onTap: () {
                      Navigator.of(context).pop();
                      state.navigateTo(AppTab.goals);
                    },
                  ),
                  _DrawerNavTile(
                    icon: Icons.school_outlined,
                    label: isKid ? 'Öğren' : 'Finans Okulu',
                    selected: state.currentTab == AppTab.learn,
                    onTap: () {
                      Navigator.of(context).pop();
                      state.navigateTo(AppTab.learn);
                    },
                  ),
                  if (isParent && !isKid)
                    _DrawerNavTile(
                      icon: Icons.family_restroom_outlined,
                      label: 'Aile Modu',
                      selected: state.currentTab == AppTab.family,
                      onTap: () {
                        Navigator.of(context).pop();
                        state.navigateTo(AppTab.family);
                      },
                    ),
                  _DrawerNavTile(
                    icon: Icons.chat_outlined,
                    label: isKid ? 'Koç' : 'Koç Sohbeti',
                    selected: state.currentTab == AppTab.chat ||
                        state.currentTab == AppTab.chatHistory,
                    onTap: () {
                      Navigator.of(context).pop();
                      state.navigateTo(AppTab.chat);
                    },
                  ),
                  const Divider(),
                  _DrawerNavTile(
                    icon: Icons.person_outline,
                    label: isKid ? 'Profilim' : 'Hesabım & Koç Hafızası',
                    selected: state.currentTab == AppTab.account ||
                        state.currentTab == AppTab.memory,
                    onTap: () {
                      Navigator.of(context).pop();
                      state.navigateTo(AppTab.account);
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  state.logout();
                },
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Çıkış yap'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOnboardingOverlay(
    BuildContext context,
    AppState state,
    LedgerPalette palette,
  ) {
    final step = _tourSteps[_tourStep];
    return Material(
      color: Colors.black54,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: LedgerSheet(
              showBinderHoles: true,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      SectionEyebrow(
                        'Hoş geldiniz turu (${_tourStep + 1}/${_tourSteps.length})',
                      ),
                      TextButton(
                        onPressed: state.completeOnboarding,
                        child: const Text('Turu atla'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    step.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    step.description,
                    style: TextStyle(
                      fontSize: 14,
                      color: palette.mutedForeground,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      if (_tourStep > 0)
                        OutlinedButton(
                          onPressed: () {
                            final prev = _tourStep - 1;
                            setState(() => _tourStep = prev);
                            state.navigateTo(_tourSteps[prev].tab);
                          },
                          child: const Text('Geri'),
                        )
                      else
                        const SizedBox.shrink(),
                      ElevatedButton(
                        onPressed: () {
                          if (_tourStep + 1 < _tourSteps.length) {
                            final next = _tourStep + 1;
                            setState(() => _tourStep = next);
                            state.navigateTo(_tourSteps[next].tab);
                          } else {
                            state.navigateTo(AppTab.dashboard);
                            state.completeOnboarding();
                          }
                        },
                        child: Text(
                          _tourStep + 1 < _tourSteps.length
                              ? 'İleri'
                              : 'Başlayalım',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DrawerNavTile extends StatelessWidget {
  const _DrawerNavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = LedgerPalette.of(context);
    return ListTile(
      leading: Icon(
        icon,
        color: selected ? palette.primary : palette.mutedForeground,
      ),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
          color: selected ? palette.primary : palette.foreground,
        ),
      ),
      selected: selected,
      selectedTileColor: palette.primary.withValues(alpha: 0.1),
      onTap: onTap,
    );
  }
}
