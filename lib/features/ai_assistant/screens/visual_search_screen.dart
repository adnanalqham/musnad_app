import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../core/config/musnad_ai_config.dart';
import '../../../core/theme/musnad_colors.dart';
import '../../../core/theme/musnad_design.dart';
import '../../../core/theme/musnad_typography.dart';
import '../../../domain/entities/ai_models.dart';
import '../../../localization/app_locale_controller.dart';
import '../../../localization/app_strings.dart';
import '../../../presentation/widgets/musnad_primitives.dart';
import '../presentation/musnad_ai_controller.dart';
import '../presentation/widgets/ai_cards.dart';
import '../presentation/widgets/musnad_ai_icons.dart';

class VisualSearchScreen extends StatefulWidget {
  const VisualSearchScreen({super.key, this.appendToChat = false});
  final bool appendToChat;

  @override
  State<VisualSearchScreen> createState() => _VisualSearchScreenState();
}

class _VisualSearchScreenState extends State<VisualSearchScreen> {
  final _picker = ImagePicker();

  Future<void> _pick(ImageSource source, String locale) async {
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
                    ? 'Image exceeds 10 MB limit.'
                    : 'حجم الصورة يتجاوز الحد المسموح (10 MB).',
              ),
            ),
          );
        }
        return;
      }
      if (!mounted) return;
      context.read<MusnadAiController>().selectImage(bytes, file.name);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              locale == 'en'
                  ? 'Could not open image source: $e'
                  : 'تعذر فتح مصدر الصورة: $e',
            ),
          ),
        );
      }
    }
  }

  String _methodLabel(String method, bool isEn) => switch (method) {
        MusnadAiConfig.methodPad => 'MobileNetV2 Pad',
        MusnadAiConfig.methodClassical => isEn ? 'Classical HSV+Sobel' : 'كلاسيكي HSV+Sobel',
        _ => isEn ? 'MobileNetV2 Crop (Default)' : 'MobileNetV2 Crop (افتراضي)',
      };

  void _openMethodSheet(BuildContext context, String locale, MusnadAiController aiCtrl) {
    final isEn = locale == 'en';
    showMusnadBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(
          MusnadSpace.screenX,
          MusnadSpace.md,
          MusnadSpace.screenX,
          MusnadSpace.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const MusnadSheetHandle(),
            Text(
              isEn ? 'Feature Extraction Method' : 'طريقة استخراج الخصائص',
              style: MusnadTypography.heading(locale, size: 17.5),
            ),
            const SizedBox(height: 10),
            for (final m in const [
              MusnadAiConfig.methodCrop,
              MusnadAiConfig.methodPad,
              MusnadAiConfig.methodClassical,
            ])
              MusnadListRow(
                locale: locale,
                title: _methodLabel(m, isEn),
                showDivider: m != MusnadAiConfig.methodClassical,
                trailing: aiCtrl.selectedImageMethod == m
                    ? const Icon(Icons.check_rounded, color: MusnadColors.sabaeanRed)
                    : const SizedBox.shrink(),
                onTap: () {
                  aiCtrl.setImageMethod(m);
                  Navigator.of(ctx).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<AppLocaleController>().localeCode;
    final isEn = locale == 'en';
    final aiCtrl = context.watch<MusnadAiController>();
    final bytes = aiCtrl.selectedImageBytes;
    final resp = aiCtrl.imageMatchResponse;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEn ? 'Visual Artifact Search' : 'البحث البصري عن الآثار'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MusnadSpace.screenX,
          MusnadSpace.xs,
          MusnadSpace.screenX,
          MusnadSpace.xl,
        ),
        children: [
          // Tall unobstructed museum preview plinth (NEVER crops artifacts!)
          Container(
            height: 264,
            decoration: BoxDecoration(
              color: MusnadColors.plinth,
              borderRadius: BorderRadius.circular(MusnadRadius.lg),
              border: Border.all(color: MusnadColors.borderHairline),
            ),
            clipBehavior: Clip.antiAlias,
            child: bytes == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const VisualScanVectorIcon(
                            size: 46,
                            color: MusnadColors.sabaeanRed,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            isEn
                                ? 'Select a photograph to preview before visual comparison'
                                : 'اختر صورة لمعاينتها كاملةً قبل المقارنة البصرية',
                            textAlign: TextAlign.center,
                            style: MusnadTypography.body(
                              locale,
                              size: 13.8,
                              color: MusnadColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Image.memory(bytes, fit: BoxFit.contain),
                      ),
                      PositionedDirectional(
                        top: 8,
                        end: 8,
                        child: IconButton.filled(
                          onPressed: aiCtrl.clearSelectedImage,
                          style: IconButton.styleFrom(
                            backgroundColor: MusnadColors.obsidian.withValues(alpha: 0.78),
                            foregroundColor: MusnadColors.ivory,
                          ),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          tooltip: isEn ? 'Remove image' : 'إزالة الصورة',
                        ),
                      ),
                    ],
                  ),
          ),

          if (bytes != null) ...[
            const SizedBox(height: 8),
            Text(
              '${aiCtrl.selectedImageName ?? ''} · ${(bytes.length / 1024).toStringAsFixed(0)} KB · ${isEn ? 'in-memory only' : 'في الذاكرة فقط'}',
              style: MusnadTypography.caption(locale, size: 11.6),
            ),
          ],

          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(ImageSource.gallery, locale),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(isEn ? 'Gallery' : 'المعرض'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _pick(ImageSource.camera, locale),
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: Text(isEn ? 'Camera' : 'الكاميرا'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          // Native selector row replacing verbose wrapping chips
          MusnadListRow(
            locale: locale,
            kicker: isEn ? 'Extraction Method' : 'طريقة استخراج الخصائص',
            title: _methodLabel(aiCtrl.selectedImageMethod, isEn),
            onTap: () => _openMethodSheet(context, locale, aiCtrl),
          ),

          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: (bytes == null || aiCtrl.isMatchingImage)
                ? null
                : () => aiCtrl.runImageMatch(
                      locale: locale,
                      appendToChat: widget.appendToChat,
                    ),
            icon: aiCtrl.isMatchingImage
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: MusnadColors.ivory,
                    ),
                  )
                : const Icon(Icons.search_rounded, size: 19),
            label: Text(
              aiCtrl.isMatchingImage
                  ? (isEn ? 'Analyzing visual features…' : 'جارٍ مقارنة الخصائص البصرية…')
                  : (isEn ? 'Analyze Image' : 'تحليل ومطابقة الصورة'),
            ),
          ),

          const SizedBox(height: 14),
          AiScientificDisclaimerBanner(
            locale: locale,
            isWarning: true,
            text: isEn
                ? 'Experimental visual matching: cosine similarity is a technical indicator only, NOT confirmed archaeological identification.'
                : 'بحث بصري تجريبي: درجة التشابه مؤشر تقني أولي فقط، وليست تحديداً أثرياً مؤكداً.',
          ),

          if (aiCtrl.imageMatchError != null) ...[
            const SizedBox(height: 16),
            MusnadInlineNotice(
              locale: locale,
              isWarning: true,
              text: aiCtrl.imageMatchError!,
            ),
            if (bytes != null && !aiCtrl.isMatchingImage) ...[
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: () => aiCtrl.runImageMatch(
                    locale: locale,
                    appendToChat: widget.appendToChat,
                  ),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: Text(isEn ? 'Retry' : 'إعادة المحاولة'),
                ),
              ),
            ],
          ],

          if (resp != null) ...[
            const SizedBox(height: 22),
            if (!resp.hasSufficientEvidence || resp.matches.isEmpty) ...[
              Text(
                isEn ? 'Insufficient Visual Evidence' : 'أدلة بصرية غير كافية',
                style: MusnadTypography.heading(locale, size: 17),
              ),
              const SizedBox(height: 6),
              Text(
                resp.localizedMessage(locale),
                style: MusnadTypography.body(locale, size: 13.8),
              ),
              const SizedBox(height: 4),
              Text(
                '${isEn ? 'Top cosine' : 'أعلى تشابه'}: ${(resp.topSimilarity * 100).toStringAsFixed(1)}% < ${(resp.thresholdUsed * 100).toStringAsFixed(0)}%',
                style: MusnadTypography.caption(locale, size: 12),
              ),
            ] else ...[
              Text(
                isEn
                    ? 'Visual Candidates (Not Confirmed)'
                    : 'المرشحات البصرية (ليست تطابقاً مؤكداً)',
                style: MusnadTypography.heading(locale, size: 17),
              ),
              const SizedBox(height: 4),
              Text(
                resp.localizedMessage(locale),
                style: MusnadTypography.caption(locale, size: 12),
              ),
              const SizedBox(height: 8),
              ...resp.matches.asMap().entries.map((entry) => _VisualMatchRow(
                    match: entry.value,
                    locale: locale,
                    showDivider: entry.key < resp.matches.length - 1,
                  )),
            ],
          ],
        ],
      ),
    );
  }
}

class _VisualMatchRow extends StatelessWidget {
  const _VisualMatchRow({
    required this.match,
    required this.locale,
    required this.showDivider,
  });

  final AiImageMatchItem match;
  final String locale;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(locale);
    final isEn = locale == 'en';
    final isHigh = match.similarityBand == 'high_similarity_candidate';

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: MusnadColors.borderHairline))
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(MusnadRadius.md),
                child: Container(
                  width: 78,
                  height: 78,
                  color: MusnadColors.plinth,
                  child: Image.asset(
                    match.thumbAssetPath,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Icon(Icons.museum_outlined),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      match.localizedTitle(locale),
                      style: MusnadTypography.heading(locale, size: 14.5),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isHigh
                          ? (isEn ? 'High similarity candidate (unconfirmed)' : 'مرشح مرتفع التشابه (غير مؤكد)')
                          : (isEn ? 'Low/moderate candidate — verify manually' : 'مرشح منخفض/متوسط — يلزم تحقق بشري'),
                      style: MusnadTypography.caption(
                        locale,
                        size: 11.4,
                        color: isHigh ? MusnadColors.olive : MusnadColors.sabaeanRed,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 7),
                    LinearProgressIndicator(
                      value: match.similarityScore.clamp(0.0, 1.0),
                      backgroundColor: MusnadColors.surfaceMuted,
                      color: isHigh ? MusnadColors.olive : MusnadColors.antiqueGold,
                      minHeight: 5,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Cosine: ${(match.similarityScore * 100).toStringAsFixed(1)}%',
                      style: MusnadTypography.caption(locale, size: 11.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (match.linkedEntities.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: match.linkedEntities.map((le) {
                return ActionChip(
                  label: Text(
                    '${s.entityTypeLabel(le.entityType)}: ${le.localizedTitle(locale)}',
                    style: const TextStyle(fontSize: 11.2),
                  ),
                  onPressed: () => showAiDocumentDetailSheet(
                    context,
                    docId: le.docId,
                    entityType: le.entityType,
                    entityId: le.entityId,
                    title: le.localizedTitle(locale),
                    locale: locale,
                  ),
                );
              }).toList(),
            ),
          ],
          if (match.citations.isNotEmpty)
            AiCitationListCard(citations: match.citations, locale: locale),
        ],
      ),
    );
  }
}
