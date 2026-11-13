import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_palette.dart';
import '../../state/app_state.dart';
import '../../widgets/ledger.dart';
import '../../widgets/notification_bell.dart';
import '../account/account_screen.dart';
import '../account/memory_screen.dart';
import '../chat/chat_history_screen.dart';
import '../chat/chat_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../family/family_screen.dart';
import '../goals/goals_screen.dart';
import '../income_expense/income_expense_screen.dart';
import '../learn/learn_screen.dart';
import '../transactions/transactions_screen.dart';
import 'shell_controller.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final ShellController _controller = ShellController();
  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onControllerChanged);
    _screens = [
      DashboardScreen(
        onOpenTransactions: ({String? mode}) =>
            _controller.openTransactions(mode: mode),
        onOpenGoals: ({String? tab, String? goalId, String? envelopeSlug}) =>
            _controller.openGoals(
              tab: tab,
              goalId: goalId,
              envelopeSlug: envelopeSlug,
            ),
        onOpenChat: _controller.openChat,
        onOpenLearn: _openLearn,
        onOpenFamily: _openFamily,
        onOpenIncomeExpense: _openIncomeExpense,
        onOpenAccount: () => _controller.openTab(4),
      ),
      TransactionsScreen(
        controller: _controller,
        onOpenChat: _controller.openChat,
      ),
      ChatScreen(controller: _controller),
      GoalsScreen(controller: _controller, onOpenChat: _controller.openChat),
      const AccountScreen(),
    ];
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  void _openLearn() {
    final navigator = Navigator.of(context);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => LearnScreen(
          onOpenChat: () {
            // Learn is a pushed route above the shell; pop it before switching
            // the IndexedStack to chat, otherwise the handoff is invisible.
            navigator.pop();
            _controller.openChat();
          },
        ),
      ),
    );
  }

  void _openFamily() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const FamilyScreen()));
  }

  void _openIncomeExpense() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const IncomeExpenseScreen()),
    );
  }

  Future<void> _openChatHistory() async {
    final id = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const ChatHistoryScreen()),
    );
    if (!mounted || id == null) return;
    context.read<AppState>().setResumeConversation(id);
    _controller.openChat();
  }

  void _openMemory() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const MemoryScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.of(context);
    final isKid = state.isKid;
    final destinations = isKid
        ? const [
            NavigationDestination(
              icon: Icon(Icons.savings_outlined),
              selectedIcon: Icon(Icons.savings),
              label: 'Cüzdanım',
            ),
            NavigationDestination(
              icon: Icon(Icons.wallet_outlined),
              selectedIcon: Icon(Icons.wallet),
              label: 'Hareketler',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome),
              label: 'Koç',
            ),
            NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined),
              selectedIcon: Icon(Icons.emoji_events),
              label: 'Hedefim',
            ),
            NavigationDestination(
              icon: Icon(Icons.face_outlined),
              selectedIcon: Icon(Icons.face),
              label: 'Profilim',
            ),
          ]
        : const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Panel',
            ),
            NavigationDestination(
              icon: Icon(Icons.credit_card_outlined),
              selectedIcon: Icon(Icons.credit_card),
              label: 'İşlemler',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'Koç',
            ),
            NavigationDestination(
              icon: Icon(Icons.track_changes_outlined),
              selectedIcon: Icon(Icons.track_changes),
              label: 'Hedefler',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Hesap',
            ),
          ];

    return Scaffold(
      drawer: _AppDrawer(
        controller: _controller,
        onOpenLearn: _openLearn,
        onOpenFamily: _openFamily,
        onOpenIncomeExpense: _openIncomeExpense,
        onOpenChatHistory: _openChatHistory,
        onOpenMemory: _openMemory,
      ),
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: palette.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.account_balance_wallet_outlined,
                size: 18,
                color: palette.primaryForeground,
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isKid ? 'Mini Cüzdan' : 'Cüzdan Koçu',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  isKid ? 'Senin küçük cüzdanın' : 'Ev bütçesi defteri',
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(fontSize: 9.5),
                ),
              ],
            ),
          ],
        ),
        actions: [
          NotificationBell(
            onOpenTransactions: () => _controller.openTransactions(),
            onOpenGoals: () => _controller.openGoals(),
            onOpenDashboard: () => _controller.openTab(0),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => _controller.openTab(4),
              child: CircleAvatar(
                radius: 17,
                backgroundColor: palette.secondary,
                child: Text(
                  _initials(state.displayName),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: palette.secondaryForeground,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (state.hasActiveChildProfile) _ActiveProfileBanner(state: state),
          Expanded(
            child: IndexedStack(index: _controller.index, children: _screens),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _controller.index,
        onDestinationSelected: (index) => _controller.openTab(index),
        destinations: destinations,
      ),
    );
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }
}

class _ActiveProfileBanner extends StatelessWidget {
  const _ActiveProfileBanner({required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final child = state.activeUser;
    if (child == null) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      color: palette.accent.withValues(alpha: 0.18),
      child: Row(
        children: [
          Icon(Icons.child_care, size: 16, color: palette.accentForeground),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Aile profili: ${child.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: palette.accentForeground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () async {
              await state.clearActiveProfile();
              if (context.mounted) {
                showAppSnack(context, 'Ebeveyn profiline dönüldü.');
              }
            },
            child: const Text('Dön'),
          ),
        ],
      ),
    );
  }
}

class _AppDrawer extends StatelessWidget {
  const _AppDrawer({
    required this.controller,
    required this.onOpenLearn,
    required this.onOpenFamily,
    required this.onOpenIncomeExpense,
    required this.onOpenChatHistory,
    required this.onOpenMemory,
  });

  final ShellController controller;
  final VoidCallback onOpenLearn;
  final VoidCallback onOpenFamily;
  final VoidCallback onOpenIncomeExpense;
  final VoidCallback onOpenChatHistory;
  final VoidCallback onOpenMemory;

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final palette = AppPalette.of(context);
    final isKid = state.isKid;
    final user = state.effectiveUser;
    return Drawer(
      backgroundColor: palette.background,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 12, 10),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: palette.primary,
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: [
                        BoxShadow(
                          color: palette.accent,
                          offset: const Offset(4, 4),
                          blurRadius: 0,
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.account_balance_wallet_outlined,
                      color: palette.primaryForeground,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isKid ? 'Mini Cüzdan' : 'Cüzdan Koçu',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          user?.name ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  StatusPill(
                    label: user?.roleLabel ?? 'Hesap',
                    color: palette.primary,
                  ),
                  if (user?.isDemo ?? false) ...[
                    const SizedBox(width: 6),
                    const StatusPill(label: 'Demo', color: Colors.amber),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  _DrawerItem(
                    icon: Icons.dashboard_outlined,
                    label: isKid ? 'Cüzdanım' : 'Panel',
                    onTap: () {
                      Navigator.pop(context);
                      controller.openTab(0);
                    },
                  ),
                  _DrawerItem(
                    icon: Icons.credit_card_outlined,
                    label: isKid ? 'Hareketler' : 'İşlemler',
                    onTap: () {
                      Navigator.pop(context);
                      controller.openTab(1);
                    },
                  ),
                  if (isKid)
                    _DrawerItem(
                      icon: Icons.document_scanner_outlined,
                      label: 'Fişlerim',
                      onTap: () {
                        Navigator.pop(context);
                        controller.openTransactions(mode: 'receipt');
                      },
                    )
                  else ...[
                    _DrawerItem(
                      icon: Icons.swap_vert,
                      label: 'Gelir/Gider',
                      onTap: () {
                        Navigator.pop(context);
                        onOpenIncomeExpense();
                      },
                    ),
                    _DrawerItem(
                      icon: Icons.track_changes,
                      label: 'Hedefler',
                      onTap: () {
                        Navigator.pop(context);
                        controller.openGoals(tab: 'hedefler');
                      },
                    ),
                    _DrawerItem(
                      icon: Icons.mail_outline,
                      label: 'Zarflar',
                      onTap: () {
                        Navigator.pop(context);
                        controller.openGoals(tab: 'zarflar');
                      },
                    ),
                  ],
                  _DrawerItem(
                    icon: Icons.menu_book_outlined,
                    label: isKid ? 'Öğren' : 'Dersler',
                    onTap: () {
                      Navigator.pop(context);
                      onOpenLearn();
                    },
                  ),
                  _DrawerItem(
                    icon: Icons.chat_bubble_outline,
                    label: 'Koç',
                    onTap: () {
                      Navigator.pop(context);
                      controller.openChat();
                    },
                  ),
                  if (!isKid)
                    _DrawerItem(
                      icon: Icons.history,
                      label: 'Sohbet geçmişi',
                      onTap: () {
                        Navigator.pop(context);
                        onOpenChatHistory();
                      },
                    ),
                  if (state.canManageFamily && !isKid)
                    _DrawerItem(
                      icon: Icons.groups_outlined,
                      label: 'Aile',
                      onTap: () {
                        Navigator.pop(context);
                        onOpenFamily();
                      },
                    ),
                  _DrawerItem(
                    icon: Icons.person_outline,
                    label: isKid ? 'Profilim' : 'Hesap',
                    onTap: () {
                      Navigator.pop(context);
                      controller.openTab(4);
                    },
                  ),
                  if (!isKid)
                    _DrawerItem(
                      icon: Icons.psychology_outlined,
                      label: 'Koç hafızası',
                      onTap: () {
                        Navigator.pop(context);
                        onOpenMemory();
                      },
                    ),
                  const Divider(height: 18),
                  _DrawerItem(
                    icon: state.isDark ? Icons.light_mode : Icons.dark_mode,
                    label: state.isDark ? 'Aydınlık tema' : 'Karanlık tema',
                    onTap: () {
                      state.toggleTheme();
                      Navigator.pop(context);
                    },
                  ),
                  _DrawerItem(
                    icon: Icons.logout,
                    label: 'Çıkış yap',
                    color: palette.destructive,
                    onTap: () async {
                      Navigator.pop(context);
                      await state.logout();
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Cüzdan Koçu · BTK Hackathon',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: palette.mutedForeground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return ListTile(
      dense: true,
      leading: Icon(icon, size: 20, color: color ?? palette.mutedForeground),
      title: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: color ?? palette.foreground),
      ),
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}
