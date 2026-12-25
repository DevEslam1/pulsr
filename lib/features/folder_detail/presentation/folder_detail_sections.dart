part of 'folder_detail_screen.dart';

extension _FolderDetailSections on _FolderDetailScreenState {
  Widget _buildBreadcrumbs(
    BuildContext context,
    PulsrPalette p,
    String fullPath, {
    bool compact = false,
  }) {
    final cleanPath = fullPath.replaceAll('\\', '/');
    final allParts = cleanPath.split('/').where((s) => s.isNotEmpty).toList();
    if (allParts.isEmpty) return const SizedBox.shrink();

    final isUnixAbsolute = cleanPath.startsWith('/');
    final isWindowsDrive = RegExp(r'^[A-Za-z]:$').hasMatch(allParts.first);

    // Strip Android internal storage boilerplate (`/storage/emulated/0`) from
    // visible breadcrumbs so the meaningful folder names stay readable.
    var visibleStart = 0;
    if (allParts.length > 3 &&
        allParts[0] == 'storage' &&
        allParts[1] == 'emulated' &&
        RegExp(r'^\d+$').hasMatch(allParts[2])) {
      visibleStart = 3;
    }
    final visibleCount = allParts.length - visibleStart;
    final textScale =
        MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.6);

    return GestureDetector(
      onLongPress: _copyFolderPath,
      child: Container(
        height: ((compact ? 30.0 : 34.0) * textScale).roundToDouble(),
        margin: EdgeInsets.symmetric(
          horizontal: compact ? AppSpacing.sm : Adaptive.pagePadding(context),
          vertical: AppSpacing.xxs,
        ),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.s10),
        decoration: BoxDecoration(
          color: p.surfaceContainer.withValues(alpha: 0.45),
          borderRadius: AppRadii.r12All,
          border: Border.all(
            color: p.isDark
                ? Colors.white.withValues(alpha: 0.06)
                : p.hairline,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.folder_open_rounded,
              size: 14,
              color: p.accent,
            ),
            const SizedBox(width: AppSpacing.s6),
            Expanded(
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: visibleCount,
                separatorBuilder: (_, __) => Icon(
                  Icons.chevron_right_rounded,
                  size: 14,
                  color: p.textTertiary.withValues(alpha: 0.55),
                ),
                itemBuilder: (context, visibleIndex) {
                  final index = visibleStart + visibleIndex;
                  final isLast = index == allParts.length - 1;
                  final name = allParts[index];
                  final joined = allParts.sublist(0, index + 1).join('/');
                  final subPath = isWindowsDrive && index == 0
                      ? '$joined/'
                      : isUnixAbsolute
                          ? '/$joined'
                          : joined;

                  return Center(
                    child: Material(
                      color: isLast
                          ? p.accent.withValues(alpha: 0.14)
                          : AppColors.fadeStopTransparent,
                      borderRadius: AppRadii.r8All,
                      child: InkWell(
                        borderRadius: AppRadii.r8All,
                        onTap: isLast
                            ? null
                            : () {
                                PulsrHaptics.selectionClick();
                                context.push(
                                  '/folder',
                                  extra: FolderItem(
                                    path: subPath,
                                    name: name,
                                    songCount: 0,
                                    isExcluded: _isPathExcluded(subPath),
                                  ),
                                );
                              },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.s6,
                            vertical: 3,
                          ),
                          child: Text(
                            name,
                            style: TextStyle(
                              fontSize: AppFontSize.caption,
                              fontWeight:
                                  isLast ? FontWeight.w700 : FontWeight.w500,
                              color: isLast ? p.accent : p.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
