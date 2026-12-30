import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/update_service.dart';
import 'app_theme.dart';

/// Displays an OLED / Neon dialog informing the player that a newer GitHub Release exists.
Future<void> showUpdateDialog({
  required BuildContext context,
  required UpdateInfo info,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => UpdateDialog(info: info),
  );
}

/// Stylish Dark Mode OLED/Neon update notification dialog with Download and Later buttons.
class UpdateDialog extends StatelessWidget {
  const UpdateDialog({
    super.key,
    required this.info,
  });

  final UpdateInfo info;

  Future<void> _openDownloadPage(BuildContext context) async {
    final uri = Uri.tryParse(info.releaseUrl);
    if (uri != null) {
      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        // Ignore launch failures silently so the player can keep playing.
      }
    }
    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final trimmedNotes = info.releaseNotes.length > 360
        ? '${info.releaseNotes.substring(0, 360).trim()}…'
        : info.releaseNotes;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: AppColors.cyan, width: 1.6),
      ),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.cyan.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.system_update_alt_rounded,
              color: AppColors.cyan,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'Yra naujas atnaujinimas!',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 390,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'v${info.currentVersion}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 10),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        color: AppColors.cyan,
                        size: 18,
                      ),
                    ),
                    Text(
                      'v${info.latestVersion}',
                      style: const TextStyle(
                        color: AppColors.profit,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              if (trimmedNotes.isNotEmpty) ...[
                const SizedBox(height: 12),
                const Text(
                  'Kas naujo:',
                  style: TextStyle(
                    color: AppColors.cyan,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  trimmedNotes,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Vėliau',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        FilledButton.icon(
          onPressed: () => _openDownloadPage(context),
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.cyan,
            foregroundColor: const Color(0xFF04101A),
          ),
          icon: const Icon(Icons.download_rounded, size: 18),
          label: const Text(
            'Atsisiųsti',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}
