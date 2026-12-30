import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/config/musnad_ai_config.dart';
import '../../../core/theme/musnad_colors.dart';
import '../../../core/theme/musnad_design.dart';
import '../../../core/theme/musnad_typography.dart';
import '../../../core/utils/external_link_helper.dart';
import '../../../domain/entities/ai_models.dart';
import '../../../localization/app_locale_controller.dart';
import '../../../presentation/entity_navigator.dart';
import '../../../presentation/widgets/musnad_primitives.dart';
import '../presentation/musnad_ai_controller.dart';
import '../presentation/widgets/musnad_ai_icons.dart';

/// Direct ChatGPT / Gemini–style conversational assistant screen.
/// Clean empty canvas, fixed bottom composer, inline image attach,
/// readable answers, and quiet expandable sources sheet underneath.
class MusnadAiChatScreen extends StatefulWidget {
  const MusnadAiChatScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  State<MusnadAiChatScreen> createState() => _MusnadAiChatScreenState();
}

class _MusnadAiChatScreenState extends State<MusnadAiChatScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _picker = ImagePicker();

  @override
  void dispose() {
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 180,
        duration: MusnadMotion.standard,
        curve: MusnadMotion.easeOutMuseum,
      );
    });
  }

  Future<void> _pickImage(ImageSource source, String locale) async {
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 88,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > MusnadAiConfig.maxUploadBytes) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                locale == 'en'
                    ? 'Image is too large (max 10 MB).'
                    : 'حجم الصورة كبير جداً (الحد الأقصى 10 MB).',
              ),
            ),
          );
        }
        return;
      }
      if (!mounted) return;
      context.read<MusnadAiController>().selectImage(bytes, file.name);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              locale == 'en'
                  ? 'Could not open image source.'
                  : 'تعذر فتح مصدر الصورة.',
            ),
          ),
        );
      }
    }
  }

  void _showAttachSheet(String locale) {
    final isEn = locale == 'en';
    final p = context.musnad;
    showMusnadBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            MusnadSpace.screenX,
            MusnadSpace.md,
            MusnadSpace.screenX,
            MusnadSpace.md,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MusnadSheetHandle(),
              MusnadListRow(
                locale: locale,
                leading: Icon(Icons.photo_library_outlined, color: p.accent, size: 22),
                title: isEn ? 'Choose from gallery' : 'اختيار من المعرض',
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.gallery, locale);
                },
              ),
              MusnadListRow(
                locale: locale,
                leading: Icon(Icons.photo_camera_outlined, color: p.accent, size: 22),
                title: isEn ? 'Take a photo' : 'التقاط صورة',
                showDivider: false,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickImage(ImageSource.camera, locale);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _send(String locale) {
    final aiCtrl = context.read<MusnadAiController>();
    final hasImage = aiCtrl.selectedImageBytes != null;
    final text = _ctrl.text.trim();
    if (!hasImage && text.isEmpty) return;

    if (hasImage) {
      _ctrl.clear();
      aiCtrl.runImageMatch(locale: locale, appendToChat: true);
      aiCtrl.clearSelectedImage();
      _scrollToBottom();
      return;
    }

    _ctrl.clear();
    aiCtrl.askQuestion(text, locale: locale);
    _scrollToBottom();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final aiCtrl = context.watch<MusnadAiController>();
    final attachedBytes = aiCtrl.selectedImageBytes;
    final busy = aiCtrl.isSending || aiCtrl.isMatchingImage;

    final body = Column(
      children: [
        Expanded(
          child: aiCtrl.messages.isEmpty
              ? Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MusnadAiEmblemIcon(size: 40, color: p.accent),
                        const SizedBox(height: 16),
                        Text(
                          isEn
                              ? 'Ask about Yemen\'s heritage'
                              : 'اسأل عن تاريخ اليمن',
                          textAlign: TextAlign.center,
                          style: MusnadTypography.display(
                            locale,
                            size: 22,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isEn
                              ? 'Ask about a kingdom, site, or inscription, or attach a photo.'
                              : 'اسأل عن حضارة أو موقع أو نقش، أو أرفق صورة.',
                          textAlign: TextAlign.center,
                          style: MusnadTypography.body(
                            locale,
                            size: 14.2,
                            color: p.textMuted,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollCtrl,
                  padding: const EdgeInsets.fromLTRB(
                    MusnadSpace.screenX,
                    MusnadSpace.sm,
                    MusnadSpace.screenX,
                    MusnadSpace.lg,
                  ),
                  itemCount: aiCtrl.messages.length,
                  itemBuilder: (_, idx) {
                    return _CleanMessageBubble(
                      message: aiCtrl.messages[idx],
                      locale: locale,
                    );
                  },
                ),
        ),

        // Fixed clean bottom composer (ChatGPT / Gemini style)
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (attachedBytes != null) ...[
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(MusnadRadius.md),
                        child: Container(
                          width: 72,
                          height: 72,
                          color: p.plinth,
                          child: Image.memory(attachedBytes, fit: BoxFit.cover),
                        ),
                      ),
                      PositionedDirectional(
                        top: -6,
                        end: -6,
                        child: InkWell(
                          onTap: aiCtrl.clearSelectedImage,
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: p.text,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.close_rounded,
                              size: 14,
                              color: p.background,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Container(
                  padding: const EdgeInsetsDirectional.fromSTEB(6, 4, 5, 4),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: p.hairline),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton(
                        onPressed: busy ? null : () => _showAttachSheet(locale),
                        icon: Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 22,
                          color: p.textSecondary,
                        ),
                        tooltip: isEn ? 'Attach image' : 'إرفاق صورة',
                      ),
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.send,
                          style: TextStyle(color: p.text, fontSize: 15),
                          onSubmitted: (_) => _send(locale),
                          decoration: InputDecoration(
                            hintText: isEn
                                ? 'Ask a question…'
                                : 'اكتب سؤالك هنا…',
                            hintStyle: TextStyle(color: p.textMuted, fontSize: 14.5),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton.filled(
                        onPressed: busy ? null : () => _send(locale),
                        style: IconButton.styleFrom(
                          backgroundColor: MusnadColors.sabaeanRed,
                          foregroundColor: MusnadColors.ivory,
                          minimumSize: const Size(40, 40),
                          shape: const CircleBorder(),
                        ),
                        icon: busy
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: MusnadColors.ivory,
                                ),
                              )
                            : Icon(
                                isEn ? Icons.arrow_upward_rounded : Icons.arrow_upward_rounded,
                                size: 20,
                              ),
                        tooltip: isEn ? 'Send' : 'إرسال',
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEn ? 'Assistant' : 'المساعد'),
        actions: [
          if (aiCtrl.messages.isNotEmpty)
            IconButton(
              onPressed: aiCtrl.clearChat,
              icon: const Icon(Icons.edit_square, size: 20),
              tooltip: isEn ? 'New chat' : 'محادثة جديدة',
            ),
        ],
      ),
      body: body,
    );
  }
}

class _CleanMessageBubble extends StatelessWidget {
  const _CleanMessageBubble({
    required this.message,
    required this.locale,
  });

  final AiChatMessage message;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    final isEn = locale == 'en';

    // User bubble (compact, aligned to end)
    if (message.role == AiMessageRole.user) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          margin: const EdgeInsets.only(bottom: 18),
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
          decoration: BoxDecoration(
            color: p.userBubble,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message.imageBytes != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(
                    message.imageBytes!,
                    height: 150,
                    fit: BoxFit.contain,
                  ),
                ),
                if (message.text.isNotEmpty) const SizedBox(height: 8),
              ],
              if (message.text.isNotEmpty)
                Text(
                  message.text,
                  style: MusnadTypography.body(
                    locale,
                    size: 14.6,
                    color: p.userBubbleText,
                    height: 1.5,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    // Loading state
    if (message.kind == AiMessageKind.loading) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          children: [
            MusnadAiEmblemIcon(size: 18, color: p.accent),
            const SizedBox(width: 10),
            SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
            ),
            const SizedBox(width: 10),
            Text(
              isEn ? 'Thinking…' : 'جارٍ البحث…',
              style: MusnadTypography.caption(locale, size: 13, color: p.textMuted),
            ),
          ],
        ),
      );
    }

    // Image match response (clean, unboxed, honest 1-line note)
    if (message.kind == AiMessageKind.imageResult && message.imageResponse != null) {
      final resp = message.imageResponse!;
      return Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: MusnadAiEmblemIcon(size: 19, color: p.accent),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!resp.hasSufficientEvidence || resp.matches.isEmpty)
                    Text(
                      isEn
                          ? 'No sufficiently similar photo was found in the available collection.'
                          : 'لم أجد صورة مشابهة بما يكفي في المجموعة المتاحة.',
                      style: MusnadTypography.body(locale, size: 14.8, color: p.text),
                    )
                  else ...[
                    Text(
                      isEn
                          ? 'Closest visual matches (not confirmed identification):'
                          : 'أقرب الصور المشابهة بصرياً (ليست تطابقاً مؤكداً):',
                      style: MusnadTypography.body(locale, size: 14.6, color: p.text),
                    ),
                    const SizedBox(height: 10),
                    ...resp.matches.take(3).map((m) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(MusnadRadius.md),
                            onTap: m.linkedEntities.isNotEmpty
                                ? () => openEntityDossier(
                                      context,
                                      entityType: m.linkedEntities.first.entityType,
                                      entityId: m.linkedEntities.first.entityId,
                                      locale: locale,
                                    )
                                : null,
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(MusnadRadius.sm),
                                  child: Container(
                                    width: 58,
                                    height: 58,
                                    color: p.plinth,
                                    child: Image.asset(
                                      m.thumbAssetPath,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) =>
                                          Icon(Icons.museum_outlined, color: p.textMuted),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    m.localizedTitle(locale),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: MusnadTypography.heading(
                                      locale,
                                      size: 14.2,
                                      color: p.text,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )),
                    if (resp.matches.first.citations.isNotEmpty)
                      _SourcesPill(
                        citations: resp.matches.first.citations,
                        locale: locale,
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Standard Assistant answer — clean open typography like ChatGPT / Gemini!
    final topHit = message.hits.isNotEmpty ? message.hits.first : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: MusnadAiEmblemIcon(size: 19, color: p.accent),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (topHit != null && message.kind == AiMessageKind.retrievalResult) ...[
                  Text(
                    topHit.localizedTitle(locale),
                    style: MusnadTypography.heading(locale, size: 15.6, color: p.text),
                  ),
                  const SizedBox(height: 5),
                ],
                SelectableText(
                  message.text,
                  style: MusnadTypography.body(
                    locale,
                    size: 15,
                    color: message.kind == AiMessageKind.error ? MusnadColors.danger : p.text,
                    height: 1.65,
                  ),
                ),
                if (topHit != null && message.kind == AiMessageKind.retrievalResult) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _CompactActionPill(
                        label: isEn ? 'Open details' : 'عرض التفاصيل',
                        icon: Icons.open_in_new_rounded,
                        onTap: () => openEntityDossier(
                          context,
                          entityType: topHit.entityType,
                          entityId: topHit.entityId,
                          locale: locale,
                        ),
                      ),
                      if (message.citations.isNotEmpty)
                        _SourcesPill(
                          citations: message.citations,
                          locale: locale,
                        ),
                    ],
                  ),
                ] else if (message.citations.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _SourcesPill(citations: message.citations, locale: locale),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactActionPill extends StatelessWidget {
  const _CompactActionPill({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.musnad;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(MusnadRadius.pill),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: p.surfaceSoft,
          borderRadius: BorderRadius.circular(MusnadRadius.pill),
          border: Border.all(color: p.hairline),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13.5, color: p.accent),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SourcesPill extends StatelessWidget {
  const _SourcesPill({required this.citations, required this.locale});
  final List<AiCitation> citations;
  final String locale;

  @override
  Widget build(BuildContext context) {
    final isEn = locale == 'en';
    return _CompactActionPill(
      label: isEn
          ? 'Sources (${citations.length})'
          : 'المصادر (${citations.length})',
      icon: Icons.menu_book_outlined,
      onTap: () => showMusnadBottomSheet(
        context: context,
        builder: (ctx) {
          final p = ctx.musnad;
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                MusnadSpace.screenX,
                MusnadSpace.md,
                MusnadSpace.screenX,
                MusnadSpace.lg,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const MusnadSheetHandle(),
                  Text(
                    isEn ? 'Sources' : 'المصادر والمراجع',
                    style: MusnadTypography.heading(locale, size: 17, color: p.text),
                  ),
                  const SizedBox(height: 8),
                  ...citations.take(5).toList().asMap().entries.map((entry) {
                    final c = entry.value;
                    return MusnadListRow(
                      locale: locale,
                      title: c.title,
                      subtitle: [
                        c.authorOrInstitution,
                        if (c.year != null && c.year!.isNotEmpty) c.year!,
                      ].join(' · '),
                      showDivider: entry.key < (citations.length > 5 ? 4 : citations.length - 1),
                      trailing: (c.url != null && c.url!.isNotEmpty)
                          ? Icon(Icons.open_in_new_rounded, size: 16, color: p.accent)
                          : const SizedBox.shrink(),
                      onTap: (c.url != null && c.url!.isNotEmpty)
                          ? () => showExternalReferenceSheet(
                                ctx,
                                locale: locale,
                                title: c.title,
                                url: c.url!,
                                note: c.authorOrInstitution,
                              )
                          : null,
                    );
                  }),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
