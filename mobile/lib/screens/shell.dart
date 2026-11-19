import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_client.dart';
import '../core/api_service.dart';
import '../core/auth_store.dart';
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

class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key});
  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _index = 0;

  ApiService _api(BuildContext context) {
    final auth = context.read<AuthStore>();
    final client = ApiClient(baseUrl: _baseUrl(), tokenProvider: () async => auth.effectiveToken);
    return ApiService(client);
  }

  String _baseUrl() {
    const fromDefine = String.fromEnvironment('API_URL');
    if (fromDefine.isNotEmpty) return fromDefine;
    return 'http://localhost:8000';
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthStore>();
    final kid = auth.isKid;
    final user = auth.effectiveUser;
    final brand = kid ? 'Mini Cüzdan' : 'Cüzdan Koçu';
    final tabs = kid
        ? const [
            (label: 'Cüzdanım', icon: Icons.savings, screen: 'dash'),
            (label: 'Hareketler', icon: Icons.receipt_long, screen: 'tx'),
            (label: 'Hedefim', icon: Icons.flag, screen: 'goals'),
            (label: 'Öğren', icon: Icons.school, screen: 'learn'),
            (label: 'Koç', icon: Icons.auto_awesome, screen: 'chat'),
          ]
        : const [
            (label: 'Panel', icon: Icons.dashboard, screen: 'dash'),
            (label: 'İşlemler', icon: Icons.receipt_long, screen: 'tx'),
            (label: 'Hedefler', icon: Icons.flag, screen: 'goals'),
            (label: 'Öğren', icon: Icons.school, screen: 'learn'),
            (label: 'Sohbet', icon: Icons.chat_bubble, screen: 'chat'),
          ];

    final current = tabs[_index].screen;
    Widget body;
    switch (current) {
      case 'tx':
        body = TransactionsScreen(api: _api(context));
        break;
      case 'goals':
        body = GoalsScreen(api: _api(context));
        break;
      case 'learn':
        body = const LearnScreen();
        break;
      case 'chat':
        body = ChatScreen(api: _api(context));
        break;
      default:
        body = DashboardScreen(api: _api(context));
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(brand),
          Text(kid ? 'Senin küçük cüzdanın' : 'Ev bütçesi defteri', style: Theme.of(context).textTheme.bodySmall),
        ]),
        actions: [
          _BellButton(apiLoader: () => _api(context)),
          PopupMenuButton<String>(
            icon: CircleAvatar(child: Text(user.name.isEmpty ? 'C' : user.name[0].toUpperCase())),
            onSelected: (v) async {
              if (v == 'income') {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _Route(ai: _api(context), kind: 'income')));
              } else if (v == 'family' && !kid && user.role != 'individual') {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _Route(ai: _api(context), kind: 'family')));
              } else if (v == 'account') {
                await Navigator.of(context).push(MaterialPageRoute(builder: (_) => _Route(ai: _api(context), kind: 'account')));
              } else if (v == 'logout') {
                await context.read<AuthStore>().logout();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'income', child: Text('Gelir/Gider')),
              if (!kid && user.role != 'individual') const PopupMenuItem(value: 'family', child: Text('Aile')),
              const PopupMenuItem(value: 'account', child: Text('Hesap')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'logout', child: Text('Çıkış')),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(children: [
        if (auth.activeChild != null)
          MaterialBanner(
            content: Text('Aktif çocuk modu: ${auth.activeChild!.name}'),
            actions: [TextButton(onPressed: () => auth.clearActiveChild(), child: const Text('Ebeveyn profiline dön'))],
          ),
        Expanded(child: body),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: tabs.map((t) => NavigationDestination(icon: Icon(t.icon), label: t.label)).toList(),
      ),
    );
  }
}

class _BellButton extends StatelessWidget {
  const _BellButton({required this.apiLoader});
  final ApiService Function() apiLoader;
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ProactiveInsight>>(
      future: apiLoader().insights(),
      builder: (context, snap) {
        final unseen = (snap.data ?? []).where((e) => !e.isDismissed).length;
        return IconButton(
          icon: Badge(isLabelVisible: unseen > 0, label: Text('$unseen'), child: const Icon(Icons.notifications)),
          onPressed: () => _openInsights(context),
        );
      },
    );
  }

  Future<void> _openInsights(BuildContext context) async {
    final api = apiLoader();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        builder: (_, ctrl) => FutureBuilder<List<ProactiveInsight>>(
          future: api.insights(),
          builder: (ctx, snap) {
            if (snap.connectionState != ConnectionState.done) return const LoadingView();
            if (snap.hasError) return const ErrorView(message: 'Bildirimler yüklenemedi.');
            final items = snap.data ?? [];
            return ListView(controller: ctrl, padding: const EdgeInsets.all(16), children: [
              Text('Bildirimler', style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              if (items.isEmpty) const EmptyView(title: 'Bildirim yok', body: 'Henüz koç notu yok. Verilerini ekledikçe burada görünecek.'),
              for (final ins in items)
                ListTile(
                  title: Text(ins.title),
                  subtitle: Text(ins.content),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'Kapat',
                    onPressed: () async {
                      await api.dismissInsight(ins.id);
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                ),
              FilledButton.icon(
                onPressed: () async {
                  await api.refreshInsights();
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Yenile'),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _Route extends StatelessWidget {
  const _Route({required this.ai, required this.kind});
  final ApiService ai;
  final String kind;
  @override
  Widget build(BuildContext context) {
    Widget child;
    switch (kind) {
      case 'income':
        child = IncomeExpenseScreen(api: ai);
        break;
      case 'family':
        child = FamilyScreen(api: ai);
        break;
      case 'account':
        child = AccountScreen(api: ai);
        break;
      default:
        child = const SizedBox.shrink();
    }
    return Scaffold(appBar: AppBar(), body: child);
  }
}
