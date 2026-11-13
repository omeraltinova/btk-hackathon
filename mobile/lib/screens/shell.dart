import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/app_state.dart';
import '../core/auth_store.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import 'account_screen.dart';
import 'chat_screen.dart';
import 'dashboard_screen.dart';
import 'family_screen.dart';
import 'goals_screen.dart';
import 'income_expense_screen.dart';
import 'learn_screen.dart';
import 'transactions_screen.dart';

/// Mobile adaptation of the web sidebar: bottom navigation with 5 tabs,
/// secondary destinations under the Menü tab.
///
/// Adult tabs: Panel, İşlemler, Hedefler, Sohbet, Menü.
/// Kid tabs: Cüzdanım, Hareketler, Hedefim, Koç, Menüm.
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _index = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final requested = context.read<AppState>().takeRequestedTab();
    if (requested != null && requested != _index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _index = requested);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final appState = context.watch<AppState>();
    final requested = appState.takeRequestedTab();
    if (requested != null && requested != _index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _index = requested);
      });
    }
    final kid = auth.isKid;

    final tabs = kid
        ? const [
            _TabData('Cüzdanım', Icons.savings_outlined, Icons.savings),
            _TabData('Hareketler', Icons.receipt_long_outlined, Icons.receipt_long),
            _TabData('Hedefim', Icons.flag_outlined, Icons.flag),
            _TabData('Koç', Icons.chat_bubble_outline, Icons.chat_bubble),
            _TabData('Menüm', Icons.grid_view_outlined, Icons.grid_view),
          ]
        : const [
            _TabData('Panel', Icons.dashboard_outlined, Icons.dashboard),
            _TabData('İşlemler', Icons.receipt_long_outlined, Icons.receipt_long),
            _TabData('Hedefler', Icons.flag_outlined, Icons.flag),
            _TabData('Sohbet', Icons.chat_bubble_outline, Icons.chat_bubble),
            _TabData('Menü', Icons.grid_view_outlined, Icons.grid_view),
          ];

    final pages = kid
        ? const [
            DashboardScreen(),
            TransactionsScreen(),
            GoalsScreen(),
            ChatScreen(),
            MenuScreen(),
          ]
        : const [
            DashboardScreen(),
            TransactionsScreen(),
            GoalsScreen(),
            ChatScreen(),
            MenuScreen(),
          ];

    return Scaffold(
      body: Column(
        children: [
          if (auth.hasActiveProfile && auth.activeProfile != null)
            ActiveProfileBanner(profile: auth.activeProfile!),
          Expanded(
            child: IndexedStack(index: _index, children: pages),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          for (final tab in tabs)
            NavigationDestination(
              icon: Icon(tab.icon),
              selectedIcon: Icon(tab.activeIcon),
              label: tab.label,
            ),
        ],
      ),
    );
  }
}

class _TabData {
  const _TabData(this.label, this.icon, this.activeIcon);

  final String label;
  final IconData icon;
  final IconData activeIcon;
}

/// Banner shown when a parent acts as a child profile.
/// Web parity: `ActiveProfileBanner` with "Dön" button.
class ActiveProfileBanner extends StatelessWidget {
  const ActiveProfileBanner({super.key, required this.profile});

  final AuthUser profile;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      bottom: false,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: scheme.tertiary.withValues(alpha: 0.25),
        child: Row(
          children: [
            Icon(Icons.face_outlined, size: 18, color: scheme.onSurface),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${profile.name} olarak bakıyorsun',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            FilledButton.tonal(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 36),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onPressed: () =>
                  context.read<AuthStore>().clearActiveProfile(),
              child: const Text('Dön'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shared app bar: title + notification bell + theme toggle.
class CkAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CkAppBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.automaticallyImplyLeading = true,
  });

  final String title;
  final List<Widget> actions;
  final bool automaticallyImplyLeading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Text(title),
      automaticallyImplyLeading: automaticallyImplyLeading,
      actions: [
        ...actions,
        const NotificationBellButton(),
        IconButton(
          tooltip: 'Temayı değiştir',
          icon: Icon(context.watch<AppState>().dark
              ? Icons.light_mode_outlined
              : Icons.dark_mode_outlined),
          onPressed: () => context.read<AppState>().toggleTheme(),
        ),
      ],
    );
  }
}

/// Notification bell with unseen badge. Web parity: `NotificationBell` —
/// lists latest insights, deep-links by type, dismiss marks seen.
class NotificationBellButton extends StatefulWidget {
  const NotificationBellButton({super.key});

  @override
  State<NotificationBellButton> createState() => _NotificationBellButtonState();
}

class _NotificationBellButtonState extends State<NotificationBellButton> {
  List<ProactiveInsight> _insights = [];
  Set<String> _seen = {};
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Reload when the active profile changes.
    context.watch<AuthStore>().profileRevision;
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final auth = context.read<AuthStore>();
      final insights = await auth.guard(() => auth.api.insights());
      final seen = await AppState.bellSeenIds();
      if (mounted) {
        setState(() {
          _insights = insights;
          _seen = seen;
          _loading = false;
        });
      }
    } on ApiError {
      if (mounted) setState(() => _loading = false);
    }
  }

  int get _unseen =>
      _insights.where((i) => !_seen.contains(i.id)).length;

  void _openPanel() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.92,
        builder: (context, controller) => _InsightsSheet(
          insights: _insights,
          seen: _seen,
          loading: _loading,
          onRefresh: _load,
          onDismiss: _dismiss,
          scrollController: controller,
        ),
      ),
    ).then((_) {
      AppState.markBellSeen(_insights.map((i) => i.id));
      if (mounted) {
        setState(() => _seen = {..._seen, ..._insights.map((i) => i.id)});
      }
    });
  }

  Future<void> _dismiss(ProactiveInsight insight) async {
    setState(() => _insights =
        _insights.where((i) => i.id != insight.id).toList());
    try {
      await context.read<AuthStore>().api.dismissInsight(insight.id);
    } on ApiError catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IconButton(
          tooltip: 'Bildirimler',
          icon: const Icon(Icons.notifications_outlined),
          onPressed: _openPanel,
        ),
        if (_unseen > 0)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.error,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${_unseen > 9 ? '9+' : _unseen}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _InsightsSheet extends StatelessWidget {
  const _InsightsSheet({
    required this.insights,
    required this.seen,
    required this.loading,
    required this.onRefresh,
    required this.onDismiss,
    required this.scrollController,
  });

  final List<ProactiveInsight> insights;
  final Set<String> seen;
  final bool loading;
  final Future<void> Function() onRefresh;
  final Future<void> Function(ProactiveInsight) onDismiss;
  final ScrollController scrollController;

  /// Deep-link target tab by insight type (web behavior).
  int? _tabFor(ProactiveInsight insight) {
    final type = insight.insightType;
    if (type.contains('receipt') || type.contains('recurring')) return 1;
    if (type.contains('saving') || type.contains('goal')) return 2;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('Bildirimler',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const Spacer(),
              IconButton(
                tooltip: 'Yenile',
                icon: const Icon(Icons.refresh),
                onPressed: onRefresh,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: loading && insights.isEmpty
                ? const LoadingView(label: 'Bildirimler yükleniyor…')
                : insights.isEmpty
                    ? const EmptyView(
                        icon: Icons.notifications_none_outlined,
                        title: 'Bildirimin yok',
                        body:
                            'Koçun sana özel içgörü ürettiğinde burada göreceksin.',
                      )
                    : RefreshIndicator(
                        onRefresh: onRefresh,
                        child: ListView.separated(
                          controller: scrollController,
                          itemCount: insights.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final insight = insights[index];
                            final fresh = !seen.contains(insight.id);
                            return Dismissible(
                              key: ValueKey(insight.id),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                alignment: Alignment.centerRight,
                                padding:
                                    const EdgeInsets.only(right: 16),
                                decoration: BoxDecoration(
                                  color: scheme.error,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Icon(Icons.delete_outline,
                                    color: Colors.white),
                              ),
                              onDismissed: (_) => onDismiss(insight),
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                  side: BorderSide(
                                      color: fresh
                                          ? scheme.primary
                                          : scheme.outline
                                              .withValues(alpha: 0.5)),
                                ),
                                tileColor: fresh
                                    ? scheme.primary.withValues(alpha: 0.08)
                                    : scheme.surface,
                                leading: Icon(
                                  insight.severity == 'critical'
                                      ? Icons.error_outline
                                      : insight.severity == 'warning'
                                          ? Icons.warning_amber_outlined
                                          : Icons.info_outline,
                                  color: insight.severity == 'info'
                                      ? scheme.primary
                                      : scheme.error,
                                ),
                                title: Text(insight.title,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700)),
                                subtitle: Text(
                                  '${formatDateTR(insight.createdAt)}\n${insight.content}',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                isThreeLine: true,
                                onTap: () {
                                  Navigator.of(context).pop();
                                  final tab = _tabFor(insight);
                                  if (tab != null) {
                                    context
                                        .read<AppState>()
                                        .requestTab(tab);
                                  }
                                },
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

/// Secondary destinations (mobile adaptation: web sidebar items that don't
/// fit the 5-tab bottom bar).
class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final user = auth.currentUser;
    final kid = auth.isKid;
    final text = Theme.of(context).textTheme;

    final items = <_MenuEntry>[
      if (!kid)
        _MenuEntry(
          'Gelir/Gider',
          'Dağılım ve geçmiş detayı',
          Icons.pie_chart_outline,
          const IncomeExpenseScreen(),
        ),
      _MenuEntry(
        'Dersler',
        'Finans Okulu ve bu hafta sorusu',
        Icons.school_outlined,
        const LearnScreen(),
      ),
      if (user != null && !user.isIndividual && !kid)
        _MenuEntry(
          'Aile',
          'Çocuk profilleri ve aile özeti',
          Icons.family_restroom_outlined,
          const FamilyScreen(),
        ),
      _MenuEntry(
        kid ? 'Profilim' : 'Hesap',
        'Profil, dışa aktarma, hafıza',
        Icons.person_outline,
        const AccountScreen(),
      ),
    ];

    return Scaffold(
      appBar: CkAppBar(
        title: kid ? 'Menüm' : 'Menü',
        automaticallyImplyLeading: false,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (user != null)
            LedgerCard(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor:
                        Theme.of(context).colorScheme.secondary,
                    child: Text(
                      user.name.isNotEmpty
                          ? user.name[0].toUpperCase()
                          : '?',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user.name,
                            style: text.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800)),
                        Text(
                          user.role == 'parent'
                              ? 'Ebeveyn'
                              : user.role == 'child'
                                  ? 'Çocuk'
                                  : 'Bireysel',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          for (final item in items) ...[
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(item.icon,
                    color: Theme.of(context).colorScheme.primary),
                title: Text(item.title,
                    style:
                        const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text(item.subtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => item.screen),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => context.read<AuthStore>().signOut(),
            icon: const Icon(Icons.logout),
            label: const Text('Çıkış yap'),
          ),
        ],
      ),
    );
  }
}

class _MenuEntry {
  const _MenuEntry(this.title, this.subtitle, this.icon, this.screen);

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget screen;
}
