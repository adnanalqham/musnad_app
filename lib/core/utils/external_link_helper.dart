import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/musnad_colors.dart';
import '../theme/musnad_typography.dart';

/// Opens a calm confirmation sheet displaying the external reference URL.
/// The app never makes background API calls or auto-loads remote resources;
/// users can copy the URL offline or explicitly open it in their device browser.
Future<void> showExternalReferenceSheet(
  BuildContext context, {
  required String locale,
  required String title,
  required String url,
  String? note,
}) async {
  final isAr = locale == 'ar';
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: MusnadColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
    ),
    builder: (ctx) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: MusnadColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Text(
                title,
                style: MusnadTypography.heading(locale, size: 17),
              ),
              const SizedBox(height: 8),
              Text(
                isAr
                    ? 'هذا المرجع خارجي ولا يلزم فتحه لتصفح التطبيق. يمكنك نسخ الرابط أو فتحه في المتصفح عند توفر اتصال.'
                    : 'This reference is external and not required for offline reading. Copy the link or open it in your browser when online.',
                style: MusnadTypography.body(
                  locale,
                  size: 13.5,
                  color: MusnadColors.textSecondary,
                ),
              ),
              if (note != null && note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: MusnadColors.ivory,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: MusnadColors.antiqueGold.withValues(alpha: 0.6)),
                  ),
                  child: Text(
                    note,
                    style: MusnadTypography.caption(locale, size: 12.5, color: MusnadColors.charcoal),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: MusnadColors.ivorySoft,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: MusnadColors.border),
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    url,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: MusnadColors.info,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: url));
                        if (ctx.mounted) {
                          Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                isAr ? 'تم نسخ الرابط.' : 'Link copied.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: Text(isAr ? 'نسخ الرابط' : 'Copy link'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        final uri = Uri.tryParse(url);
                        if (uri != null) {
                          try {
                            final launched = await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                            if (!launched && ctx.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'تعذر فتح المتصفح. تم حفظ الرابط في الحافظة.'
                                        : 'Could not open browser. Link copied to clipboard.',
                                  ),
                                ),
                              );
                              await Clipboard.setData(ClipboardData(text: url));
                            }
                          } catch (_) {
                            await Clipboard.setData(ClipboardData(text: url));
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    isAr
                                        ? 'تم نسخ الرابط لفتحه لاحقاً في المتصفح.'
                                        : 'Link copied to open later in a browser.',
                                  ),
                                ),
                              );
                            }
                          }
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      icon: const Icon(Icons.open_in_new_rounded, size: 18),
                      label: Text(isAr ? 'فتح في المتصفح' : 'Open browser'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
