import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../data/api_client.dart';
import '../../data/models/chat_events.dart';
import '../../data/models/domain.dart';
import '../../data/repositories/coach_repos.dart';
import '../../providers/data_providers.dart';
import '../../providers/providers.dart';
import '../../widgets/charts.dart';
import '../../widgets/common.dart';
import '../../widgets/simple_markdown.dart';
import 'voice_services.dart';

/// One chat bubble's view model. Tool events render as compact trace chips,
/// charts and images as attachments, approvals as action cards.
class ChatBubble {
  ChatBubble.user(this.content)
      : role = 'user',
        toolName = null,
        chart = null,
        imageUrl = null,
        approval = null;

  ChatBubble.assistant(this.content)
      : role = 'assistant',
        toolName = null,
        chart = null,
        imageUrl = null,
        approval = null;

  ChatBubble.toolCall(this.toolName)
      : role = 'tool',
        content = '',
        chart = null,
        imageUrl = null,
        approval = null;

  ChatBubble.toolResult(this.toolName, this.chart)
      : role = 'tool',
        content = '',
        imageUrl = null,
        approval = null;

  ChatBubble.image(this.imageUrl, String alt)
      : role = 'tool',
        content = alt,
        toolName = null,
        chart = null,
        approval = null;

  ChatBubble.approval(this.approval)
      : role = 'tool',
        content = '',
        toolName = null,
        chart = null,
        imageUrl = null;

  final String role;
  String content;
  final String? toolName;
  final ChatChartSpec? chart;
  final String? imageUrl;
  Map<String, dynamic>? approval; // approval_required payload
}

/// Sohbet: streaming agent chat with tool trace, charts, images, approvals,
/// receipt attachment and voice (STT/TTS).
class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({super.key, this.initialConversationId});

  final String? initialConversationId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final ImagePicker _picker = ImagePicker();

  final List<ChatBubble> _bubbles = <ChatBubble>[];
  String? _conversationId;
  bool _streaming = false;
  bool _recording = false;
  Uint8List? _attachedReceipt;
  String? _attachedReceiptName;
  String? _attachedReceiptType;
  StreamSubscription<ChatStreamEvent>? _subscription;
  int _bubbleKey = 0;

  @override
  void initState() {
    super.initState();
    if (widget.initialConversationId != null) {
      _loadConversation(widget.initialConversationId!);
    } else {
      // Consume a pending lesson prompt from the Learn screen.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final String? prompt = ref.read(lessonPromptProvider);
        if (prompt != null && prompt.isNotEmpty) {
          ref.read(lessonPromptProvider.notifier).state = null;
          _input.text = prompt;
          _send();
        }
      });
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _loadConversation(String conversationId) async {
    try {
      final ConversationMessages data =
          await ref.read(conversationRepoProvider).messages(conversationId);
      if (!mounted) return;
      setState(() {
        _conversationId = data.conversationId;
        _bubbles.clear();
        for (final ConversationMessage m in data.messages) {
          if (m.role == 'user') {
            _bubbles.add(ChatBubble.user(m.content));
          } else if (m.role == 'assistant') {
            _bubbles.add(ChatBubble.assistant(m.content));
          } else if (m.role == 'tool' && m.toolName != null) {
            _bubbles.add(ChatBubble.toolResult(m.toolName!, null));
          }
          for (final ConversationAttachment a in m.attachments) {
            if (a.type == 'chart' && a.chart != null) {
              _bubbles.add(ChatBubble.toolResult('chart', ChatChartSpec.fromJson(a.chart!)));
            } else if (a.type == 'image' && a.imageUrl != null) {
              _bubbles.add(ChatBubble.image(a.imageUrl!, a.altText ?? 'Görsel'));
            } else if (a.type == 'report') {
              _bubbles.add(ChatBubble.assistant(
                '📄 ${a.title ?? 'Aylık Koç Raporu'} hazır: ${a.filename ?? 'rapor.docx'}\n\n'
                'Raporu panelden indirebilirsin.',
              ));
            }
          }
        }
      });
      _scrollToBottom();
    } on ApiException catch (e) {
      if (mounted) showToast(context, e.detail, error: true);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _pickReceipt() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.length > kMaxReceiptBytes) {
        if (mounted) showToast(context, 'Maks 5 MB', error: true);
        return;
      }
      setState(() {
        _attachedReceipt = bytes;
        _attachedReceiptName = file.name;
        _attachedReceiptType = 'image/jpeg';
      });
    } catch (_) {
      if (mounted) showToast(context, 'Fiş seçilemedi, tekrar dener misin?', error: true);
    }
  }

  Future<void> _takePhoto() async {
    try {
      final XFile? file = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null) return;
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.length > kMaxReceiptBytes) {
        if (mounted) showToast(context, 'Maks 5 MB', error: true);
        return;
      }
      setState(() {
        _attachedReceipt = bytes;
        _attachedReceiptName = 'fis_${DateTime.now().millisecondsSinceEpoch}.jpg';
        _attachedReceiptType = 'image/jpeg';
      });
    } catch (_) {
      if (mounted) showToast(context, 'Fotoğraf çekilemedi, tekrar dener misin?', error: true);
    }
  }

  Future<void> _toggleRecording() async {
    final VoiceRecorderService recorder = ref.read(voiceRecorderProvider);
    if (_recording) {
      setState(() => _recording = false);
      try {
        final Uint8List? audio = await recorder.stopAndReturnBytes();
        if (audio == null || audio.isEmpty) return;
        if (mounted) showToast(context, 'Ses çözülüyor…');
        final String text = await ref.read(mediaRepoProvider).stt(
              audio,
              'kayit.wav',
              'audio/wav',
            );
        if (text.isNotEmpty && mounted) {
          _input.text = text;
        } else if (mounted) {
          showToast(context, 'Sesini çözemedim, tekrar dener misin?', error: true);
        }
      } on ApiException catch (e) {
        if (mounted) showToast(context, e.detail, error: true);
      } catch (_) {
        if (mounted) showToast(context, 'Ses kaydı alınamadı, tekrar dener misin?', error: true);
      }
      return;
    }
    try {
      await recorder.start();
      setState(() => _recording = true);
    } on VoiceException catch (e) {
      if (mounted) showToast(context, e.message, error: true);
    } catch (_) {
      if (mounted) showToast(context, 'Mikrofon başlatılamadı.', error: true);
    }
  }

  void _send({String? approvalId, String? approvalDecision}) {
    final String message = _input.text.trim();
    if (_streaming) return;
    if (message.isEmpty && _attachedReceipt == null && approvalId == null) return;

    if (approvalId == null) {
      setState(() {
        _bubbles.add(ChatBubble.user(message.isEmpty ? '📎 Fiş ekledim' : message));
        _input.clear();
      });
      _scrollToBottom();
    }

    final ChatRepository repo = ref.read(chatRepoProvider);
    final StringBuffer buffer = StringBuffer();
    int? assistantIndex;

    setState(() => _streaming = true);

    _subscription = repo
        .stream(
      message: approvalId != null ? '' : (message.isEmpty ? 'Bu fişi analiz et' : message),
      conversationId: _conversationId,
      receiptImageBase64:
          _attachedReceipt == null ? null : base64Encode(_attachedReceipt!),
      receiptFilename: _attachedReceiptName,
      receiptContentType: _attachedReceiptType,
      approvalId: approvalId,
      approvalDecision: approvalDecision,
    )
        .listen(
      (ChatStreamEvent event) {
        setState(() {
          switch (event) {
            case MessageStartEvent():
              _conversationId = event.conversationId;
            case DeltaEvent():
              buffer.write(event.content);
              if (assistantIndex == null) {
                _bubbles.add(ChatBubble.assistant(buffer.toString()));
                assistantIndex = _bubbles.length - 1;
              } else {
                _bubbles[assistantIndex!].content = buffer.toString();
              }
            case ToolCallEvent():
              _bubbles.add(ChatBubble.toolCall(event.toolName));
            case ToolResultEvent():
              _bubbles.add(ChatBubble.toolResult(event.toolName, event.chart));
            case ImageEvent():
              _bubbles.add(ChatBubble.image(event.imageUrl, event.altText));
            case ApprovalRequiredEvent():
              _bubbles.add(ChatBubble.approval(<String, dynamic>{
                'approval_id': event.approvalId,
                'tool_name': event.toolName,
                'action_label': event.actionLabel,
                'summary': event.summary,
                'details': event.details,
              }));
            case DoneEvent():
              break;
          }
        });
        _scrollToBottom();
      },
      onError: (Object error) {
        setState(() {
          _streaming = false;
          _attachedReceipt = null;
          _attachedReceiptName = null;
          _attachedReceiptType = null;
          if (error is ApiException) {
            _bubbles.add(ChatBubble.assistant(error.detail));
          } else {
            _bubbles.add(ChatBubble.assistant(
              'Şu an verine erişemedim, tekrar dener misin?',
            ));
          }
        });
        _scrollToBottom();
      },
      onDone: () {
        setState(() {
          _streaming = false;
          _attachedReceipt = null;
          _attachedReceiptName = null;
          _attachedReceiptType = null;
        });
        _scrollToBottom();
        // Auto TTS on kid mode.
        final bool autoTts = ref.read(autoTtsProvider).valueOrNull ?? false;
        final bool isKid = ref.read(kidModeProvider);
        if ((autoTts || isKid) && assistantIndex != null) {
          ref.read(ttsProvider).speak(
                'msg-${_bubbleKey++}',
                _bubbles[assistantIndex!].content,
              );
        }
      },
    );
  }

  void _respondApproval(Map<String, dynamic> approval, bool approved) {
    final String approvalId = approval['approval_id'] as String;
    // Replace the approval card with the decision, then continue the stream.
    final int index = _bubbles.indexWhere(
      (ChatBubble b) => b.approval != null && b.approval!['approval_id'] == approvalId,
    );
    setState(() {
      if (index >= 0) {
        _bubbles[index] = ChatBubble.assistant(
          approved ? '✅ Onayladın, uygulanıyor…' : '👍 Tamam, bu adımı atladım.',
        );
      }
    });
    _send(approvalId: approvalId, approvalDecision: approved ? 'approved' : 'rejected');
  }

  void _newChat() {
    _subscription?.cancel();
    setState(() {
      _bubbles.clear();
      _conversationId = null;
      _streaming = false;
      _attachedReceipt = null;
    });
  }

  /// Download an authenticated link (e.g. `/api/reports/{id}/download` DOCX)
  /// and hand it to the system share sheet.
  Future<void> _downloadAttachment(BuildContext context, String href) async {
    try {
      showToast(context, 'İndiriliyor…');
      final List<int> bytes;
      if (href.contains('/api/reports/')) {
        final String reportId = href.split('/').reversed.take(2).last;
        bytes = await ref.read(mediaRepoProvider).downloadReport(reportId);
      } else {
        bytes = await ref.read(apiClientProvider).download(href).then((r) => r.bodyBytes);
      }
      final Directory dir = await getTemporaryDirectory();
      final String filename = href.contains('/api/reports/')
          ? 'aylik-koc-raporu-${DateTime.now().millisecondsSinceEpoch}.docx'
          : href.split('/').last;
      final File file = File('${dir.path}/$filename');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)]);
    } on ApiException catch (e) {
      if (context.mounted) showToast(context, e.detail, error: true);
    } catch (_) {
      if (context.mounted) {
        showToast(context, 'İndirilemedi, tekrar dener misin?', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final bool isKid = ref.watch(kidModeProvider);

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(isKid ? 'Koç' : 'Sohbet'),
        actions: [
          IconButton(
            tooltip: 'Yeni sohbet',
            icon: const Icon(Icons.add_comment_outlined),
            onPressed: _streaming ? null : _newChat,
          ),
          IconButton(
            tooltip: 'Sohbet geçmişi',
            icon: const Icon(Icons.history),
            onPressed: () => context.go('/chat/history'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _bubbles.isEmpty
                ? _ChatHero(
                    isKid: isKid,
                    onSuggestion: (String suggestion) {
                      _input.text = suggestion;
                      _send();
                    },
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    itemCount: _bubbles.length,
                    itemBuilder: (BuildContext context, int index) =>
                        _buildBubble(context, _bubbles[index]),
                  ),
          ),
          _InputBar(
            controller: _input,
            streaming: _streaming,
            recording: _recording,
            hasAttachment: _attachedReceipt != null,
            isKid: isKid,
            onSend: () => _send(),
            onPickReceipt: _pickReceipt,
            onTakePhoto: _takePhoto,
            onToggleRecording: _toggleRecording,
            onRemoveAttachment: () => setState(() {
              _attachedReceipt = null;
              _attachedReceiptName = null;
              _attachedReceiptType = null;
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(BuildContext context, ChatBubble bubble) {
    final LedgerPalette p = context.palette;
    switch (bubble.role) {
      case 'user':
        return Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10, left: 48),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            constraints: const BoxConstraints(maxWidth: 320),
            decoration: BoxDecoration(
              color: p.primary,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(16),
                bottomRight: Radius.circular(5),
              ),
            ),
            child: Text(
              bubble.content,
              style: TextStyle(fontSize: 14, color: p.onPrimary, height: 1.4),
            ),
          ),
        );
      case 'assistant':
        return Align(
          alignment: Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.only(bottom: 10, right: 32),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            constraints: const BoxConstraints(maxWidth: 340),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
                bottomLeft: Radius.circular(5),
                bottomRight: Radius.circular(16),
              ),
              border: Border.all(color: p.border.withValues(alpha: 0.9)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SimpleMarkdown(
                  data: bubble.content,
                  onLinkTap: (String href) => _downloadAttachment(context, href),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: InkWell(
                    onTap: () => ref.read(ttsProvider).speak(
                          'msg-${bubble.content.hashCode}',
                          bubble.content,
                        ),
                    borderRadius: BorderRadius.circular(999),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(Icons.volume_up_outlined, size: 16, color: p.mutedForeground),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      case 'tool':
        if (bubble.approval != null) {
          return _ApprovalCard(
            approval: bubble.approval!,
            onApprove: () => _respondApproval(bubble.approval!, true),
            onReject: () => _respondApproval(bubble.approval!, false),
          );
        }
        if (bubble.chart != null) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _ChatChartCard(spec: bubble.chart!),
          );
        }
        if (bubble.imageUrl != null) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: Image.network(
                  bubble.imageUrl!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: p.muted.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      bubble.content,
                      style: TextStyle(fontSize: 12.5, color: p.mutedForeground),
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        // Tool trace chip
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: p.muted.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: p.border.withValues(alpha: 0.6)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    bubble.content.isEmpty ? Icons.bolt : Icons.check_circle_outline,
                    size: 13,
                    color: p.ring,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    bubble.toolName ?? '',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFamily: 'monospace',
                      color: p.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

/// Approval card for data-changing agent tools (İK-7 / v0.28 consent flow).
class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({required this.approval, required this.onApprove, required this.onReject});

  final Map<String, dynamic> approval;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    final List<String> details =
        (approval['details'] as List<dynamic>?)?.cast<String>() ?? const <String>[];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.accent.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.accent.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 16, color: p.onAccent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  approval['action_label'] as String? ?? 'Onay bekleniyor',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: p.foreground,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            approval['summary'] as String? ?? '',
            style: TextStyle(fontSize: 12.5, color: p.mutedForeground, height: 1.4),
          ),
          if (details.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final String detail in details)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(color: p.mutedForeground, shape: BoxShape.circle),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        detail,
                        style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onReject,
                  child: const Text('Hayır'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: onApprove,
                  child: const Text('Onayla'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Chart attachment inside the chat stream (bar/pie/monthly).
class _ChatChartCard extends StatelessWidget {
  const _ChatChartCard({required this.spec});

  final ChatChartSpec spec;

  static List<ChartPoint> _points(ChatChartSpec spec) => [
        for (final ChatChartPoint point in spec.data)
          ChartPoint(
            point.label,
            (point.value * 100).round(),
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return HardShadowCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            spec.title,
            style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.foreground),
          ),
          if (spec.subtitle != null)
            Text(
              spec.subtitle!,
              style: TextStyle(fontSize: 11.5, color: p.mutedForeground),
            ),
          const SizedBox(height: 10),
          if (spec.type == 'pie')
            LedgerPieChart(points: _points(spec))
          else
            LedgerBarChart(points: _points(spec)),
        ],
      ),
    );
  }
}

/// Empty-chat hero with kid-mode suggestions.
class _ChatHero extends StatelessWidget {
  const _ChatHero({required this.isKid, required this.onSuggestion});

  final bool isKid;
  final void Function(String) onSuggestion;

  static const List<String> _kidSuggestions = [
    'Harçlığımı nasıl biriktirim?',
    'Faiz nedir?',
    'Kumbarama ne kadar oldu?',
  ];

  static const List<String> _suggestions = [
    'Bu ay markete ne kadar harcadık?',
    'Aboneliklerimi gözden geçir',
    'Kredi kartının asgarisini ödesem ne olur?',
    'Bu ay nasıl gidiyoruz?',
  ];

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: p.primary,
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                  bottomLeft: Radius.circular(20),
                  bottomRight: Radius.circular(11),
                ),
              ),
              child: Icon(
                isKid ? Icons.auto_awesome : Icons.account_balance_wallet,
                color: p.onPrimary,
                size: 28,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              isKid ? 'Koçun burada!' : 'Cüzdan Koçun burada!',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: p.foreground,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isKid
                  ? 'Sor bakalım, birlikte öğrenelim.'
                  : 'Harcamalarını sorun, koçun verine bakıp cevaplasın.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: p.mutedForeground, height: 1.4),
            ),
            const SizedBox(height: 18),
            for (final String suggestion in isKid ? _kidSuggestions : _suggestions)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: HardShadowCard(
                  color: p.muted.withValues(alpha: 0.35),
                  shadowColor: p.border,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  onTap: () => onSuggestion(suggestion),
                  child: Text(
                    suggestion,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.foreground),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bottom input bar: text field, attachment, mic, send.
class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.streaming,
    required this.recording,
    required this.hasAttachment,
    required this.isKid,
    required this.onSend,
    required this.onPickReceipt,
    required this.onTakePhoto,
    required this.onToggleRecording,
    required this.onRemoveAttachment,
  });

  final TextEditingController controller;
  final bool streaming;
  final bool recording;
  final bool hasAttachment;
  final bool isKid;
  final VoidCallback onSend;
  final VoidCallback onPickReceipt;
  final VoidCallback onTakePhoto;
  final VoidCallback onToggleRecording;
  final VoidCallback onRemoveAttachment;

  @override
  Widget build(BuildContext context) {
    final LedgerPalette p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.card,
        border: Border(top: BorderSide(color: p.border.withValues(alpha: 0.8))),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (hasAttachment)
              Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: p.muted.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    Icon(Icons.image_outlined, size: 16, color: p.mutedForeground),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Fiş eklendi',
                        style: TextStyle(fontSize: 12, color: p.mutedForeground),
                      ),
                    ),
                    InkWell(
                      onTap: onRemoveAttachment,
                      child: Icon(Icons.close, size: 15, color: p.mutedForeground),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  PopupMenuButton<String>(
                    tooltip: 'Fiş ekle',
                    icon: Icon(Icons.add_photo_alternate_outlined, color: p.mutedForeground),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    onSelected: (String v) {
                      if (v == 'gallery') onPickReceipt();
                      if (v == 'camera') onTakePhoto();
                    },
                    itemBuilder: (BuildContext context) => const [
                      PopupMenuItem(value: 'camera', child: Text('📷 Fotoğraf çek')),
                      PopupMenuItem(value: 'gallery', child: Text('🖼️ Galeriden seç')),
                    ],
                  ),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => onSend(),
                      decoration: InputDecoration(
                        hintText: isKid ? 'Koçuna sor…' : 'Koçuna bir şey sor…',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(color: p.border),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Mic
                  InkWell(
                    onTap: streaming ? null : onToggleRecording,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: recording ? p.destructive : p.muted.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        recording ? Icons.stop : Icons.mic_none,
                        size: 20,
                        color: recording ? p.onDestructive : p.mutedForeground,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Send
                  InkWell(
                    onTap: streaming ? null : onSend,
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: streaming ? p.muted : p.primary,
                        shape: BoxShape.circle,
                      ),
                      child: streaming
                          ? Padding(
                              padding: const EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: p.mutedForeground,
                              ),
                            )
                          : Icon(Icons.send_rounded, size: 20, color: p.onPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
