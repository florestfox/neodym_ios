import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:neodym/services/locale_controller.dart';
import 'package:neodym/services/theme_settings_service.dart';
import 'package:neodym/widgets/liquid_glass_container.dart';
import 'package:url_launcher/url_launcher.dart';

/// Warm gold / amber Liquid Glass card allowing users to support Nanda_18
/// via Saweria (`https://saweria.co/Nanda18`) or copy the link with one tap.
class SupportDeveloperCard extends StatelessWidget {
  const SupportDeveloperCard({
    super.key,
    this.compact = false,
  });

  final bool compact;

  static const String saweriaUrl = 'https://saweria.co/Nanda18';
  static const Color _goldLight = Color(0xFFFFD166);
  static const Color _amberWarm = Color(0xFFF59E0B);
  static const Color _amberDeep = Color(0xFFD97706);

  Future<void> _openSaweria(BuildContext context) async {
    final l10n = context.l10n;
    final uri = Uri.parse(saweriaUrl);
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.cannotOpenLinkMessage(saweriaUrl))),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.failedOpenLinkMessage(saweriaUrl))),
        );
      }
    }
  }

  Future<void> _copySaweriaLink(BuildContext context) async {
    final l10n = context.l10n;
    await Clipboard.setData(const ClipboardData(text: saweriaUrl));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.saweriaLinkCopied)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = NeodymThemeScope.paletteOf(context);
    final accentText = palette.isLight ? _amberDeep : _goldLight;

    return LiquidGlassContainer(
      borderRadius: compact ? 22 : 24,
      padding: EdgeInsets.all(compact ? 15 : 18),
      highlighted: true,
      tintColor: palette.isLight
          ? const Color(0xFFFFFBEB)
          : const Color(0xFF261C0E),
      borderColor: _amberWarm.withValues(alpha: palette.isLight ? 0.65 : 0.58),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: compact ? 42 : 48,
                height: compact ? 42 : 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  gradient: const LinearGradient(
                    colors: [_goldLight, _amberWarm],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _amberWarm.withValues(alpha: 0.36),
                      blurRadius: 16,
                      spreadRadius: -2,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.coffee_rounded,
                  color: Color(0xFF1E1404),
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.supportDeveloperHeading,
                      style: TextStyle(
                        color: accentText,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.6,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.supportDeveloperTitle,
                      style: TextStyle(
                        color: palette.textPrimary,
                        fontSize: compact ? 15.5 : 17.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.favorite_rounded,
                color: _amberWarm.withValues(alpha: 0.85),
                size: 20,
              ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            l10n.supportDeveloperDescription,
            style: TextStyle(
              color: palette.textSecondary,
              fontSize: compact ? 12.5 : 13,
              height: 1.48,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => _openSaweria(context),
                  borderRadius: BorderRadius.circular(15),
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_goldLight, _amberWarm],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: _amberWarm.withValues(alpha: 0.34),
                          blurRadius: 16,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.local_cafe_rounded,
                          color: Color(0xFF1E1404),
                          size: 19,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            l10n.supportViaSaweria,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Color(0xFF1E1404),
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.open_in_new_rounded,
                          color: Color(0xFF1E1404),
                          size: 14,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: l10n.copySaweriaLinkTooltip,
                child: InkWell(
                  onTap: () => _copySaweriaLink(context),
                  borderRadius: BorderRadius.circular(15),
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: _amberWarm.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: _amberWarm.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Icon(
                      Icons.copy_rounded,
                      color: accentText,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
