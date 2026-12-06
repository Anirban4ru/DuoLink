import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_banner.dart';
import 'package:duolink/design_system/widgets/duo_button.dart';
import 'package:duolink/design_system/widgets/duo_state_view.dart';
import 'package:duolink/design_system/widgets/duo_status_pill.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Debug-only component gallery (Milestone M1) verifying tokens, buttons, bubbles, banners, and states.
class DesignGalleryScreen extends StatelessWidget {
  const DesignGalleryScreen({
    required this.onToggleBrightness,
    super.key,
  });

  final VoidCallback onToggleBrightness;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('DuoLink Design Gallery'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Toggle light or dark theme',
            constraints: BoxConstraints(
              minWidth: t.minTapTarget,
              minHeight: t.minTapTarget,
            ),
            onPressed: onToggleBrightness,
            icon: Icon(
              c.brightness == Brightness.dark
                  ? LucideIcons.info
                  : LucideIcons.slidersHorizontal,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.all(t.space16),
        children: <Widget>[
          Text('Typography & Tabular Figures', style: text.titleMedium),
          SizedBox(height: t.space8),
          Text('Headline 28 · Quiet & Private', style: text.headlineMedium),
          Text('Title 22 · Two-Person Space', style: text.titleLarge),
          Text(
            'Body 16 · Designed for calm daily messaging.',
            style: text.bodyLarge,
          ),
          Text(
            '00:14:28 · 38 ms RTT · 0.0% loss',
            style: text.bodySmall?.copyWith(
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          SizedBox(height: t.space24),
          Text('Status Indicators & Banners', style: text.titleMedium),
          SizedBox(height: t.space8),
          const Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              DuoStatusPill(
                icon: LucideIcons.shieldCheck,
                label: 'Calls DTLS-SRTP',
                tone: DuoStatusTone.ok,
              ),
              DuoStatusPill(
                icon: LucideIcons.wifi,
                label: 'Reconnecting',
                tone: DuoStatusTone.warn,
              ),
              DuoStatusPill(
                icon: LucideIcons.wifiOff,
                label: 'Offline',
                tone: DuoStatusTone.danger,
              ),
            ],
          ),
          SizedBox(height: t.space12),
          DuoBanner(
            message: 'Video paused to protect audio quality.',
            tone: DuoBannerTone.warn,
            actionLabel: 'Resume',
            onAction: () {},
          ),
          SizedBox(height: t.space24),
          Text('Buttons & Call Controls', style: text.titleMedium),
          SizedBox(height: t.space8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              DuoButton(
                label: 'Create Space',
                icon: LucideIcons.lock,
                onPressed: () {},
              ),
              DuoButton(
                label: 'Secondary Action',
                variant: DuoButtonVariant.secondary,
                onPressed: () {},
              ),
              DuoButton(
                label: 'Delete Data',
                variant: DuoButtonVariant.destructive,
                onPressed: () {},
              ),
            ],
          ),
          SizedBox(height: t.space16),
          Wrap(
            alignment: WrapAlignment.spaceEvenly,
            spacing: t.space16,
            runSpacing: t.space12,
            children: <Widget>[
              DuoCallCircleButton(
                icon: LucideIcons.micOff,
                label: 'Mute',
                onPressed: () {},
              ),
              DuoCallCircleButton(
                icon: LucideIcons.volume2,
                label: 'Speaker',
                isActive: true,
                onPressed: () {},
              ),
              DuoCallCircleButton(
                icon: LucideIcons.phoneOff,
                label: 'End',
                isDestructive: true,
                onPressed: () {},
              ),
            ],
          ),
          SizedBox(height: t.space24),
          Text('Message Bubbles', style: text.titleMedium),
          SizedBox(height: t.space8),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: EdgeInsets.all(t.space12),
              decoration: BoxDecoration(
                color: c.bubbleIncoming,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(t.radius16),
                  topRight: Radius.circular(t.radius16),
                  bottomRight: Radius.circular(t.radius16),
                  bottomLeft: Radius.circular(t.radius4),
                ),
              ),
              child: Text(
                'Incoming message sample · 14:22',
                style: text.bodyLarge,
              ),
            ),
          ),
          SizedBox(height: t.space8),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: EdgeInsets.all(t.space12),
              decoration: BoxDecoration(
                color: c.bubbleOutgoing,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(t.radius16),
                  topRight: Radius.circular(t.radius16),
                  bottomLeft: Radius.circular(t.radius16),
                  bottomRight: Radius.circular(t.radius4),
                ),
              ),
              child: Text(
                'Outgoing message sample · 14:23',
                style: text.bodyLarge?.copyWith(color: c.bubbleOutgoingText),
              ),
            ),
          ),
          SizedBox(height: t.space24),
          const DuoStateView.empty(
            title: 'No messages yet',
            description: 'Say hello to start your private conversation.',
          ),
        ],
      ),
    );
  }
}
