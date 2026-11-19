import 'dart:async';

import 'package:cuzdan_kocu/core/theme/app_colors.dart';
import 'package:cuzdan_kocu/core/widgets/app_toast.dart';
import 'package:cuzdan_kocu/core/widgets/ledger_surfaces.dart';
import 'package:cuzdan_kocu/features/chat/widgets/chat_message_bubble.dart';
import 'package:cuzdan_kocu/features/chat/widgets/voice_session_strip.dart';
import 'package:cuzdan_kocu/models/chat_models.dart';
import 'package:cuzdan_kocu/state/auth_controller.dart';
import 'package:cuzdan_kocu/state/chat_controller.dart';
import 'package:cuzdan_kocu/state/core_providers.dart';
import 'package:cuzdan_kocu/state/voice_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

const List<String> _adultSuggestions = <String>[
  'Bu ay markete ne kadar harcadım?',
  'Market harcamam ay ay nasıl değişti?',
  'Hedeflerimi göster',
  'Aboneliklerim nasıl gidiyor?',
  'Çocuğuma faiz nedir kumbarayla anlat',
];

const List<String> _kidSuggestions = <String>[
  'Harçlığımı nasıl biriktiririm?',
  'Faiz nedir, kumbarayla anlatır mısın?',
  'Bu ay nereye para harcamışım?',
  'Bayram paramı nasıl saklamalıyım?',
];

const int _maxChatReceiptBytes = 5 * 1024 * 1024;

String? _mimeForChatReceipt(String filename) {
  final lower = filename.toLowerCase();
  if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  return null;
}

/// Live AI Coach Chat screen (`/chat`) matching `ChatStream.tsx` + mobile voice/camera ergonomics.
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _draftCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  String _activePanel = 'chat'; // 'chat' | 'tools'
  int _suggestionIndex = 0;
  Timer? _suggestionTimer;
  Timer? _voiceHintTimer;
  bool _showVoiceHint = false;
  String? _fileError;

  @override
  void initState() {
    super.initState();
    _suggestionTimer = Timer.periodic(const Duration(milliseconds: 4200), (_) {
      if (!mounted) return;
      final isKid = ref.read(isKidModeProvider);
      final list = isKid ? _kidSuggestions : _adultSuggestions;
      setState(() => _suggestionIndex = (_suggestionIndex + 1) % list.length);
    });

    final store = ref.read(localStoreProvider);
    if (!store.readVoiceHintShown()) {
      _showVoiceHint = true;
      _voiceHintTimer = Timer(const Duration(seconds: 8), () {
        _dismissVoiceHint();
      });
    }

    Future<void>.microtask(() {
      ref.read(chatProvider.notifier).consumePendingMessageIfAny();
    });
  }

  @override
  void dispose() {
    _suggestionTimer?.cancel();
    _voiceHintTimer?.cancel();
    _draftCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _dismissVoiceHint() {
    if (!_showVoiceHint) return;
    _voiceHintTimer?.cancel();
    ref.read(localStoreProvider).markVoiceHintShown();
    if (mounted) setState(() => _showVoiceHint = false);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendDraft() async {
    final text = _draftCtrl.text.trim();
    if (text.isEmpty) return;
    _draftCtrl.clear();
    setState(() => _fileError = null);
    final result = await ref.read(chatProvider.notifier).sendMessage(text);
    _scrollToBottom();
    final voice = ref.read(voiceProvider);
    if (voice.autoReadReplies && result.assistantText.isNotEmpty) {
      await ref.read(voiceProvider.notifier).speakText(result.assistantText);
    }
  }

  Future<void> _attachReceiptImage() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ListTile(
              leading: const Icon(LucideIcons.camera),
              title: const Text('Kamerayla fiş çek'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(LucideIcons.imagePlus),
              title: const Text('Galeriden fiş seç'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 2048,
        imageQuality: 88,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (bytes.length > _maxChatReceiptBytes) {
        setState(() => _fileError = 'Fiş dosyası en fazla 5 MB olmalı.');
        return;
      }
      final mime =
          picked.mimeType ?? _mimeForChatReceipt(picked.name) ?? 'image/jpeg';
      if (mime != 'image/jpeg' && mime != 'image/png' && mime != 'image/webp') {
        setState(
          () => _fileError =
              'Sohbete yalnızca JPG, PNG veya WEBP fişi ekleyebilirsin.',
        );
        return;
      }
      ref
          .read(chatProvider.notifier)
          .attachReceipt(
            bytes: bytes,
            filename: picked.name.isNotEmpty ? picked.name : 'fis.jpg',
            contentType: mime,
          );
      setState(() => _fileError = null);
      if (_draftCtrl.text.trim().isEmpty) {
        _draftCtrl.text = 'Bu fişi analiz eder misin?';
      }
    } catch (_) {
      setState(() => _fileError = 'Fiş görseli okunamadı.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final chat = ref.watch(chatProvider);
    final voice = ref.watch(voiceProvider);
    final isKid = ref.watch(isKidModeProvider);
    final c = context.colors;

    ref.listen<String?>(voiceProvider.select((s) => s.notice), (_, next) {
      if (next != null && mounted) {
        showAppToast(context, next);
        ref.read(voiceProvider.notifier).clearNotice();
      }
    });

    ref.listen<int>(
      chatProvider.select((s) => s.messages.length),
      (_, _) => _scrollToBottom(),
    );

    final effectivePanel = isKid ? 'chat' : _activePanel;
    final suggestions = isKid ? _kidSuggestions : _adultSuggestions;
    final rotatingHint = suggestions[_suggestionIndex % suggestions.length];

    final micStatusLabel = voice.isVoiceChatActive
        ? voice.statusTitle
        : voice.isTranscribing
        ? 'Ses yazıya çevriliyor...'
        : voice.isListeningManual
        ? 'Dinliyorum...'
        : 'Mikrofon hazır';

    return Column(
      children: <Widget>[
        // Compact Conversation Header + Workspace Tabs
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          decoration: BoxDecoration(
            color: c.card.withValues(alpha: 0.92),
            border: Border(
              bottom: BorderSide(color: c.border.withValues(alpha: 0.75)),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'CANLI KOÇ',
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(fontSize: 10),
                        ),
                        Text(
                          'Konuşma masası',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: () => context.go('/chat/history'),
                    icon: const Icon(LucideIcons.history, size: 14),
                    label: const Text('Sohbet geçmişi'),
                  ),
                  const SizedBox(width: 6),
                  const StampLabel(text: 'Akış bağlı', rotate: false),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  _WorkspaceTabChip(
                    icon: LucideIcons.messageSquareText,
                    label: 'Sohbet',
                    active: effectivePanel == 'chat',
                    onTap: () => setState(() => _activePanel = 'chat'),
                  ),
                  if (!isKid) ...<Widget>[
                    const SizedBox(width: 6),
                    _WorkspaceTabChip(
                      icon: LucideIcons.wrench,
                      label: 'Araç izi',
                      badgeCount: chat.toolTrace.length,
                      active: effectivePanel == 'tools',
                      onTap: () => setState(() => _activePanel = 'tools'),
                    ),
                  ],
                  const Spacer(),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: (chat.isStreaming || chat.isHydrating)
                        ? null
                        : () async {
                            await ref
                                .read(voiceProvider.notifier)
                                .stopVoiceChatSession();
                            await ref.read(voiceProvider.notifier).stopSpeech();
                            await ref
                                .read(chatProvider.notifier)
                                .startNewConversation();
                            _draftCtrl.clear();
                            setState(() {
                              _activePanel = 'chat';
                              _fileError = null;
                            });
                          },
                    icon: const Icon(LucideIcons.plus, size: 15),
                    label: const Text('Yeni sohbet'),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Main Area: Sohbet Timeline OR Araç İzi Evidence Ledger
        Expanded(
          child: effectivePanel == 'tools'
              ? _ToolTracePanel(trace: chat.toolTrace)
              : chat.isHydrating
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      CircularProgressIndicator(),
                      SizedBox(height: 10),
                      Text('Son sohbet yükleniyor...'),
                    ],
                  ),
                )
              : chat.messages.isEmpty
              ? _ChatEmptyState(
                  isKid: isKid,
                  suggestions: suggestions,
                  historyError: chat.historyError,
                  onPickSuggestion: (s) {
                    _draftCtrl.text = s;
                    setState(() {});
                  },
                )
              : ListView.separated(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                  itemCount: chat.messages.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (_, i) {
                    final msg = chat.messages[i];
                    return ChatMessageBubble(
                      message: msg,
                      isSpeaking: voice.speakingMessageId == msg.id,
                      approvalDisabled: chat.isStreaming || chat.isHydrating,
                      onSpeak: () => ref
                          .read(voiceProvider.notifier)
                          .speakText(msg.content, messageId: msg.id),
                      onApprove: msg.approval != null
                          ? () => ref
                                .read(voiceProvider.notifier)
                                .handleVoiceApprovalDecision(
                                  approvalId: msg.approval!.approvalId,
                                  approved: true,
                                )
                          : null,
                      onReject: msg.approval != null
                          ? () => ref
                                .read(voiceProvider.notifier)
                                .handleVoiceApprovalDecision(
                                  approvalId: msg.approval!.approvalId,
                                  approved: false,
                                )
                          : null,
                    );
                  },
                ),
        ),

        // Inline Voice Session Strip (Gemini Live / OpenRouter Cascade)
        VoiceSessionStrip(
          voice: voice,
          isStreaming: chat.isStreaming,
          onToggleMicPause: () =>
              ref.read(voiceProvider.notifier).toggleCascadeMicPause(),
          onStopResponse: () =>
              ref.read(voiceProvider.notifier).stopCascadeResponse(),
          onClose: () =>
              ref.read(voiceProvider.notifier).stopVoiceChatSession(),
        ),

        // One-time Voice Hint Tooltip
        if (_showVoiceHint)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: c.accent.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.accent.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: <Widget>[
                Icon(LucideIcons.mic, size: 15, color: c.foreground),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mikrofona dokun, koça sesli soru sor.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: c.foreground,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'İpucunu kapat',
                  visualDensity: VisualDensity.compact,
                  onPressed: _dismissVoiceHint,
                  icon: const Icon(LucideIcons.x, size: 15),
                ),
              ],
            ),
          ),

        // Composer Bar
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration: BoxDecoration(
            color: c.card.withValues(alpha: 0.96),
            border: Border(
              top: BorderSide(color: c.border.withValues(alpha: 0.8)),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (_fileError != null) ...<Widget>[
                ErrorCallout(message: _fileError!),
                const SizedBox(height: 6),
              ],
              if (chat.pendingReceipt != null) ...<Widget>[
                InputChip(
                  avatar: const Icon(LucideIcons.receiptText, size: 15),
                  label: Text(chat.pendingReceipt!.filename),
                  onDeleted: () =>
                      ref.read(chatProvider.notifier).clearPendingReceipt(),
                ),
                const SizedBox(height: 6),
              ],
              Row(
                children: <Widget>[
                  InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => ref
                        .read(voiceProvider.notifier)
                        .toggleAutoReadReplies(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            voice.autoReadReplies
                                ? LucideIcons.volume2
                                : LucideIcons.volumeX,
                            size: 14,
                            color: voice.autoReadReplies
                                ? c.primary
                                : c.mutedForeground,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            voice.autoReadReplies
                                ? 'Sesli oku açık'
                                : 'Sesli oku kapalı',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: voice.autoReadReplies
                                      ? c.primary
                                      : c.mutedForeground,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    micStatusLabel,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(fontSize: 11.5),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  IconButton(
                    tooltip: 'Fiş ekle',
                    visualDensity: VisualDensity.compact,
                    onPressed: (chat.isStreaming || chat.isHydrating)
                        ? null
                        : _attachReceiptImage,
                    icon: const Icon(LucideIcons.imagePlus, size: 20),
                  ),
                  IconButton(
                    tooltip: voice.isTranscribing
                        ? 'Ses yazıya çevriliyor'
                        : voice.isListeningManual
                        ? 'Ses kaydını durdur'
                        : 'Sesli yaz',
                    visualDensity: VisualDensity.compact,
                    style: voice.isListeningManual
                        ? IconButton.styleFrom(
                            backgroundColor: c.destructive,
                            foregroundColor: c.destructiveForeground,
                          )
                        : null,
                    onPressed:
                        (chat.isStreaming ||
                            chat.isHydrating ||
                            voice.isTranscribing ||
                            voice.isVoiceChatActive)
                        ? null
                        : () {
                            _dismissVoiceHint();
                            ref
                                .read(voiceProvider.notifier)
                                .toggleManualRecording();
                          },
                    icon: voice.isTranscribing
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            voice.isListeningManual
                                ? LucideIcons.square
                                : LucideIcons.mic,
                            size: 19,
                          ),
                  ),
                  IconButton(
                    tooltip: voice.isVoiceChatActive
                        ? 'Sesli sohbeti kapat'
                        : 'Sesli sohbet başlat',
                    visualDensity: VisualDensity.compact,
                    style: voice.isVoiceChatActive
                        ? IconButton.styleFrom(
                            backgroundColor: c.primary,
                            foregroundColor: c.primaryForeground,
                          )
                        : null,
                    onPressed:
                        (chat.isHydrating ||
                            (!voice.isVoiceChatActive &&
                                (chat.isStreaming ||
                                    voice.isTranscribing ||
                                    voice.isListeningManual)))
                        ? null
                        : () {
                            _dismissVoiceHint();
                            ref
                                .read(voiceProvider.notifier)
                                .toggleVoiceChatSession();
                          },
                    icon: const Icon(LucideIcons.headphones, size: 19),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: TextField(
                      controller: _draftCtrl,
                      enabled: !chat.isStreaming && !chat.isHydrating,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _sendDraft(),
                      textInputAction: TextInputAction.send,
                      decoration: InputDecoration(
                        hintText: rotatingHint,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton.filled(
                    tooltip: 'Mesaj gönder',
                    style: IconButton.styleFrom(
                      backgroundColor: c.primary,
                      foregroundColor: c.primaryForeground,
                    ),
                    onPressed:
                        (chat.isStreaming ||
                            chat.isHydrating ||
                            _draftCtrl.text.trim().isEmpty)
                        ? null
                        : _sendDraft,
                    icon: const Icon(LucideIcons.send, size: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WorkspaceTabChip extends StatelessWidget {
  const _WorkspaceTabChip({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.badgeCount = 0,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;
  final int badgeCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? c.primary : c.muted.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 14,
              color: active ? c.primaryForeground : c.mutedForeground,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                fontSize: 12,
                color: active ? c.primaryForeground : c.foreground,
              ),
            ),
            if (badgeCount > 0) ...<Widget>[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: active
                      ? c.primaryForeground.withValues(alpha: 0.2)
                      : c.card,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$badgeCount',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: active ? c.primaryForeground : c.foreground,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ChatEmptyState extends StatelessWidget {
  const _ChatEmptyState({
    required this.isKid,
    required this.suggestions,
    required this.onPickSuggestion,
    this.historyError,
  });

  final bool isKid;
  final List<String> suggestions;
  final ValueChanged<String> onPickSuggestion;
  final String? historyError;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (historyError != null) ...<Widget>[
            ErrorCallout(message: historyError!),
            const SizedBox(height: 12),
          ],
          LedgerSheet(
            padding: const EdgeInsets.fromLTRB(32, 20, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  isKid ? 'Koçun seni dinliyor' : 'Koç akışı hazır',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  isKid
                      ? "Harçlığın, kumbaran veya merak ettiğin bir şey hakkında soru sorabilirsin. Örneğin: 'Faiz nedir?' ya da 'Harçlığımı nasıl biriktiririm?'"
                      : 'Son sohbetin varsa burada açılır; yeni konuşma başlatmak için üstteki düğmeyi kullanabilirsin.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: c.mutedForeground),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Icon(LucideIcons.sparkles, size: 15, color: c.primary),
                    const SizedBox(width: 6),
                    Text(
                      'DENEYEBİLECEĞİN SORULAR',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: suggestions
                      .map(
                        (s) => ActionChip(
                          label: Text(s),
                          onPressed: () => onPickSuggestion(s),
                        ),
                      )
                      .toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolTracePanel extends StatelessWidget {
  const _ToolTracePanel({required this.trace});
  final List<ToolTraceItem> trace;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Text('KANIT DEFTERİ', style: Theme.of(context).textTheme.labelSmall),
        Text('Araç izi', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        if (trace.isEmpty)
          LedgerCard(
            child: Text(
              'İlk araç çağrısı burada görünecek. Sohbet sekmesi kalabalıklaşmadan yanıtın hangi veriye dayandığını izleyebilirsin.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          )
        else
          for (final item in trace) ...<Widget>[
            LedgerCard(
              padding: const EdgeInsets.all(13),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: (item.status == 'done' ? c.primary : c.accent)
                          .withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      item.status == 'done'
                          ? LucideIcons.check
                          : LucideIcons.loaderCircle,
                      size: 15,
                      color: item.status == 'done' ? c.primary : c.foreground,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.name,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          item.detail,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  ActiveBadge(
                    text: item.status == 'done' ? 'Tamam' : 'Çalışıyor',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
      ],
    );
  }
}
