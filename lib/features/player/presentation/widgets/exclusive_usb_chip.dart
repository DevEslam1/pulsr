// lib/features/player/presentation/widgets/exclusive_usb_chip.dart
import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_radii.dart';
import '../../../../core/constants/app_spacing.dart';
import '../../../../core/constants/app_typography.dart';
import '../../../../core/utils/error_logger.dart';
import '../../../../core/utils/l10n_extensions.dart';
import '../../../../data/services/usb_exclusive_service.dart';
import 'sync_diagnostics_sheet.dart';

/// Status chip displaying live bit-perfect USB streaming status with real-time underrun counter.
class ExclusiveUsbChip extends StatefulWidget {
  final bool compact;
  @visibleForTesting
  final UsbExclusiveService? service;

  const ExclusiveUsbChip({
    super.key,
    this.compact = false,
    this.service,
  });

  @override
  State<ExclusiveUsbChip> createState() => _ExclusiveUsbChipState();
}

class _ExclusiveUsbChipState extends State<ExclusiveUsbChip> {
  static const Duration _pollTimeout = Duration(milliseconds: 900);

  late final UsbExclusiveService _service =
      widget.service ?? UsbExclusiveService();
  StreamSubscription<UsbExclusiveStatus>? _statusSub;
  Timer? _pollTimer;

  bool _isActive = false;
  int _underruns = 0;
  UsbClockDomain _clockDomain = UsbClockDomain.unknown;
  bool _pollInFlight = false;

  @override
  void initState() {
    super.initState();
    _isActive = _service.lastStatus.streamingActive;
    _clockDomain = _service.lastStatus.clockDomain;
    _statusSub = _service.statusStream.listen((status) {
      if (mounted) {
        setState(() {
          _isActive = status.streamingActive;
          _clockDomain = status.clockDomain;
        });
        if (_isActive) {
          _startPolling();
        } else {
          _stopPolling();
        }
      }
    });

    if (_isActive) {
      _startPolling();
    }
  }

  void _startPolling() {
    if (!mounted) return;
    _pollTimer?.cancel();
    _pollDiagnostics();
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) {
        _stopPolling();
        return;
      }
      _pollDiagnostics();
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  Future<void> _pollDiagnostics() async {
    // AUDIT-FIX (P2-18): Guard against overlapping diagnostics calls and bound
    // platform waits with a timeout so slow USB queries cannot pile up.
    if (_pollInFlight || !mounted) return;
    _pollInFlight = true;
    try {
      final diag = await _service.getDiagnostics().timeout(_pollTimeout);
      if (!mounted) return;
      final isStreaming = diag['isStreamActive'] == true;
      final underruns = (diag['underrunCount'] as num?)?.toInt() ?? 0;
      final nextClockDomain = diag.containsKey('clockDomain')
          ? UsbClockDomain.fromWire(diag['clockDomain'])
          : _clockDomain;
      if (_isActive != isStreaming ||
          _underruns != underruns ||
          _clockDomain != nextClockDomain) {
        setState(() {
          _isActive = isStreaming;
          _underruns = underruns;
          _clockDomain = nextClockDomain;
        });
      }
    } catch (e, st) {
      ErrorLogger.log('USB chip diagnostics poll failed',
          error: e, stackTrace: st, category: 'ExclusiveUsbChip');
    } finally {
      _pollInFlight = false;
    }
  }

  @override
  void dispose() {
    _statusSub?.cancel();
    _stopPolling();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isActive) return const SizedBox.shrink();

    final isBitPerfect = _clockDomain.isBitPerfect;
    final badgeColor = switch (_clockDomain) {
      UsbClockDomain.bitPerfectLocked => AppColors.dacGold,
      UsbClockDomain.asrc => AppColors.warning,
      UsbClockDomain.bestEffort || UsbClockDomain.unknown => AppColors.info,
    };
    final badgeLabel = isBitPerfect
        ? context.l10n.exclusiveUsbActive
        : _clockDomain.toShortLabel();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => SyncDiagnosticsSheet.show(context),
        borderRadius: AppRadii.r20All,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact ? 8 : 10,
            vertical: widget.compact ? 3 : 5,
          ),
          decoration: BoxDecoration(
            color: badgeColor.withValues(alpha: 0.16),
            borderRadius: AppRadii.r20All,
            border: Border.all(
              color: badgeColor.withValues(alpha: 0.5),
              width: 1.0,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isBitPerfect ? AppColors.success : badgeColor,
                ),
              ),
              const SizedBox(width: AppSpacing.s6),
              Icon(
                Icons.usb_rounded,
                size: 13,
                color: badgeColor,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                badgeLabel,
                style: TextStyle(
                  color: badgeColor,
                  fontSize: AppFontSize.caption,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
              const SizedBox(width: AppSpacing.s6),
              Container(
                width: 3,
                height: 3,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: badgeColor.withValues(alpha: 0.5),
                ),
              ),
              const SizedBox(width: AppSpacing.s6),
              Text(
                context.l10n.underrunsCount(_underruns),
                style: TextStyle(
                  color: _underruns > 0
                      ? AppColors.warning
                      : badgeColor.withValues(alpha: 0.8),
                  fontSize: AppFontSize.caption,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
