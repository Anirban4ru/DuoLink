import 'dart:async';

import 'package:duolink/core/app_state_providers.dart';
import 'package:duolink/core/providers.dart';
import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:duolink/design_system/widgets/duo_state_view.dart';
import 'package:duolink/features/calls/application/call_controller.dart';
import 'package:duolink/features/calls/domain/call_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Displays real measured WebRTC telemetry (`getStats()`), Data Saver controls, and sanitized log export.
/// Never synthesizes or randomizes metrics.
class DiagnosticsScreen extends ConsumerWidget {
  const DiagnosticsScreen({super.key});

  String _fmtNum(double? value, String unit, {int decimals = 0}) {
    if (value == null) return '—';
    return '${value.toStringAsFixed(decimals)} $unit';
  }

  String _fmtKbps(double? bps) {
    if (bps == null) return '—';
    return '${(bps / 1000.0).round()} kbps';
  }

  Future<void> _copySanitizedLogs(BuildContext context, WidgetRef ref) async {
    final json = ref.read(appLoggerProvider).exportSanitizedJson();
    await Clipboard.setData(ClipboardData(text: json));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sanitized diagnostics JSON copied')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    final snap = ref.watch(callControllerProvider);
    final settings = ref.watch(appSettingsProvider);
    final env = ref.watch(appEnvProvider);
    final history = ref.watch(callDiagnosticsHistoryProvider);
    final sample = snap.latestStats ?? history.lastOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Call Diagnostics & Data Saver')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.space16),
          children: <Widget>[
            Text('Data & Quality Mode', style: text.titleMedium),
            SizedBox(height: t.space8),
            Text(
              'Applies live across video ladder caps (R0 Audio only – R4 720p) with audio-first protection.',
              style: text.bodySmall?.copyWith(color: c.textSecondary),
            ),
            SizedBox(height: t.space12),
            SegmentedButton<DataMode>(
              segments: const <ButtonSegment<DataMode>>[
                ButtonSegment<DataMode>(
                  value: DataMode.auto,
                  label: Text('Auto'),
                ),
                ButtonSegment<DataMode>(
                  value: DataMode.dataSaver,
                  label: Text('Saver'),
                ),
                ButtonSegment<DataMode>(
                  value: DataMode.highQuality,
                  label: Text('High'),
                ),
                ButtonSegment<DataMode>(
                  value: DataMode.audioOnly,
                  label: Text('Audio'),
                ),
              ],
              selected: <DataMode>{settings.dataMode},
              onSelectionChanged: (set) {
                unawaited(
                  ref
                      .read(callControllerProvider.notifier)
                      .setDataMode(set.first),
                );
              },
            ),
            SizedBox(height: t.space24),
            if (env.diagnosticsRelayToggleEnabled)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: settings.forceRelayOnly,
                onChanged: (v) => unawaited(
                  ref
                      .read(appSettingsProvider.notifier)
                      .setForceRelayOnly(enabled: v),
                ),
                title: const Text('Force TURN Relay Only'),
                subtitle: Text(
                  'Testing aid: sets iceTransportPolicy=relay for the next call to measure relayed fallback.',
                  style: text.bodySmall?.copyWith(color: c.textSecondary),
                ),
              ),
            SizedBox(height: t.space16),
            Text('Measured WebRTC Telemetry', style: text.titleMedium),
            SizedBox(height: t.space8),
            if (sample == null)
              const DuoStateView.empty(
                icon: LucideIcons.wifi,
                title: 'No call telemetry yet',
                description:
                    'Start a voice or video call to view real 1 Hz RTT, packet loss, bitrate, resolution, codec, and ICE relay measurements.',
              )
            else ...<Widget>[
              _MetricRow(label: 'Active rung', value: snap.activeRung.label),
              _MetricRow(
                label: 'ICE path',
                value: switch (sample.icePath) {
                  IcePathKind.direct => 'Direct peer-to-peer',
                  IcePathKind.relay => 'TURN relay',
                  IcePathKind.unknown => 'Unknown',
                },
              ),
              _MetricRow(
                label: 'Round-trip time',
                value: _fmtNum(sample.rttMs, 'ms'),
              ),
              _MetricRow(
                label: 'Packet loss',
                value: _fmtNum(sample.packetLossPercent, '%', decimals: 1),
              ),
              _MetricRow(
                label: 'Jitter',
                value: _fmtNum(sample.jitterMs, 'ms'),
              ),
              _MetricRow(
                label: 'Throughput',
                value: _fmtKbps(sample.outgoingBitrateBps),
              ),
              _MetricRow(
                label: 'Available estimate',
                value: _fmtKbps(sample.availableOutgoingBitrateBps),
              ),
              _MetricRow(
                label: 'Video resolution',
                value: sample.resolutionLabel,
              ),
              _MetricRow(
                label: 'Quality limitation',
                value: sample.qualityLimitationReason ?? 'none',
              ),
              _MetricRow(
                label: 'Audio / video codec',
                value:
                    '${sample.audioCodec ?? '—'} / ${sample.videoCodec ?? '—'}',
              ),
              _MetricRow(
                label: 'Measured session bytes',
                value: '${(sample.bytesUsedTotal / 1024).round()} KB',
              ),
              if (snap.isActive) ...<Widget>[
                SizedBox(height: t.space16),
                DuoButton(
                  label: 'Trigger Manual ICE Restart',
                  icon: LucideIcons.refreshCw,
                  variant: DuoButtonVariant.secondary,
                  expand: true,
                  onPressed: () => unawaited(
                    ref
                        .read(callControllerProvider.notifier)
                        .triggerManualIceRestart(),
                  ),
                ),
              ],
            ],
            SizedBox(height: t.space24),
            DuoButton(
              label: 'Copy Sanitized Logs (JSON)',
              icon: LucideIcons.copy,
              variant: DuoButtonVariant.secondary,
              expand: true,
              onPressed: () => unawaited(_copySanitizedLogs(context, ref)),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: EdgeInsets.symmetric(vertical: t.space8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.hairline)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: text.bodyMedium?.copyWith(color: c.textSecondary),
            ),
          ),
          Text(
            value,
            style: text.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
