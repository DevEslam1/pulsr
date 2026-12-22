// lib/features/quran_mode/presentation/quran_mode_screen.dart
import 'package:material_ui/material_ui.dart';
import '../../../core/utils/l10n_extensions.dart';

import '../../../core/responsive/pulsr_layout_metrics.dart';
import '../../../core/theme/aura_theme.dart';
import '../../../core/widgets/pulsr_back_button.dart';
import '../../../core/widgets/pulsr_page_pop_scope.dart';
import '../../player/presentation/widgets/quran_mode_sheet.dart';
import 'package:pulsr/core/constants/app_spacing.dart';

/// Full-screen Quran Mode surface. The interactive controls live in the shared
/// [QuranModePanel] so the sheet and this screen never drift apart.
class QuranModeScreen extends StatelessWidget {
  const QuranModeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return PulsrPagePopScope(
      child: Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          leading: const PulsrBackButton(),
          backgroundColor: p.bg,
          foregroundColor: p.textPrimary,
          elevation: 0,
          title: Text(
            context.l10n.quranMode,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
                maxWidth: PulsrLayoutMetrics.compactDialogMaxWidth),
            child: const SingleChildScrollView(
              padding:
                  EdgeInsets.only(top: AppSpacing.xxs, bottom: AppSpacing.xl),
              child: QuranModePanel(),
            ),
          ),
        ),
      ),
    );
  }
}
