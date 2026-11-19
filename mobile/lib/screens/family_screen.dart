import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api_service.dart';
import '../core/auth_store.dart';
import '../core/formatters.dart';
import '../core/models.dart';
import '../widgets/common.dart';
import '../widgets/ledger.dart';

class FamilyScreen extends StatefulWidget {
  const FamilyScreen({super.key, required this.api});
  final ApiService api;
  @override
  State<FamilyScreen> createState() => _FamilyScreenState();
}

class _FamilyScreenState extends State<FamilyScreen> {
  Future<_Data>? _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_Data> _load() async {
    final auth = context.read<AuthStore>();
    final parentToken = auth.token;
    final members = await widget.api.familyMembers(parentToken: parentToken);
    List<FamilyOverviewMember> overview = [];
    try {
      overview = await widget.api.familyOverview(parentToken: parentToken);
    } catch (_) {
      overview = [];
    }
    return _Data(members: members, overview: overview, parentToken: parentToken);
  }

  void _reload() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_Data>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const LoadingView();
        if (snap.hasError) return const ErrorView(message: 'Aile bilgileri yüklenemedi.');
        final d = snap.data!;
        final auth = context.watch<AuthStore>();
        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            LedgerSheet(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const StampChip(label: 'Aile'),
                const SizedBox(height: 12),
                Text('Aile özeti', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                for (final o in d.overview) Text('${o.name} (${o.role}): ${formatTl(o.balance)}'),
              ]),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: () => _childSheet(context, null, d.parentToken), icon: const Icon(Icons.add), label: const Text('Çocuk ekle')),
            const SizedBox(height: 12),
            for (final m in d.members)
              Card(
                child: ListTile(
                  title: Text(m.name),
                  subtitle: Text('${m.role}${m.age != null ? ' · $m.age yaş' : ''}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (auth.activeChild?.id == m.id) const ActiveBadge(label: 'Aktif'),
                    PopupMenuButton<String>(
                      onSelected: (v) async {
                        if (v == 'switch') {
                          final resp = await widget.api.switchProfile(m.id, parentToken: d.parentToken);
                          await auth.setActiveChild(resp);
                          if (context.mounted) showTurkishSnack(context, '${m.name} profiline geçildi.');
                        }
                        if (v == 'delete') {
                          await widget.api.deleteChild(m.id, parentToken: d.parentToken);
                          _reload();
                        }
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'switch', child: Text('Bu profile geç')),
                        PopupMenuItem(value: 'delete', child: Text('Kaldır')),
                      ],
                    ),
                  ]),
                  onTap: () => _childSheet(context, m, d.parentToken),
                ),
              ),
          ]),
        );
      },
    );
  }

  Future<void> _childSheet(BuildContext context, FamilyMember? existing, String? parentToken) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final birth = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(existing == null ? 'Çocuk ekle' : 'Çocuğu düzenle', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 16),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Ad')),
          const SizedBox(height: 12),
          TextField(controller: birth, decoration: const InputDecoration(labelText: 'Doğum tarihi (gg.aa.yyyy)')),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () async {
              final parts = birth.text.trim().split('.');
              DateTime dt = DateTime.now();
              if (parts.length == 3) dt = DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
              final iso = dt.toUtc().toIso8601String().split('T').first;
              if (existing == null) {
                await widget.api.createChild(name: name.text.trim(), birthDate: iso, financeLevel: 'child', parentToken: parentToken);
              } else {
                await widget.api.updateChild(existing.id, {'name': name.text.trim(), 'birth_date': iso});
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
              _reload();
            },
            child: const Text('Kaydet'),
          ),
        ]),
      ),
    );
  }
}

class _Data {
  const _Data({required this.members, required this.overview, this.parentToken});
  final List<FamilyMember> members;
  final List<FamilyOverviewMember> overview;
  final String? parentToken;
}
