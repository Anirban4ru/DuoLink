import 'package:duolink/design_system/app_colors.dart';
import 'package:duolink/design_system/app_tokens.dart';
import 'package:duolink/design_system/widgets/duo_banner.dart';
import 'package:duolink/design_system/widgets/duo_status_pill.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Honest plain-language privacy & cryptography disclosure (no unverified E2EE claims).
class EncryptionDisclosureScreen extends StatelessWidget {
  const EncryptionDisclosureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('What Is & Is Not Encrypted')),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.all(t.space16),
          children: <Widget>[
            const DuoBanner(
              message:
                  'Honest disclosure: MVP text messages are protected in transit and at rest on your Supabase backend, NOT end-to-end encrypted.',
              tone: DuoBannerTone.info,
            ),
            SizedBox(height: t.space16),
            Text('Protection Breakdown', style: text.titleMedium),
            SizedBox(height: t.space12),
            const _DisclosureCard(
              title: 'Voice & video call media',
              statusLabel: 'End-to-end encrypted (WebRTC DTLS-SRTP)',
              tone: DuoStatusTone.ok,
              icon: LucideIcons.shieldCheck,
              detail:
                  'Audio and video packets are encrypted peer-to-peer with DTLS-SRTP. When a TURN relay is required, TURN forwards encrypted media packets without decrypting payloads.',
            ),
            SizedBox(height: t.space12),
            const _DisclosureCard(
              title: 'Messages & signaling in transit',
              statusLabel: 'TLS 1.2+ / HTTPS & WSS encrypted',
              tone: DuoStatusTone.ok,
              icon: LucideIcons.lock,
              detail:
                  'Requests between your phone and Supabase Auth, PostgREST, Realtime Broadcast, and Edge Functions travel over TLS.',
            ),
            SizedBox(height: t.space12),
            const _DisclosureCard(
              title: 'Stored text messages & call metadata',
              statusLabel: 'Encrypted at rest, readable by backend admin',
              tone: DuoStatusTone.warn,
              icon: LucideIcons.shieldAlert,
              detail:
                  'Messages are isolated between your two accounts via strict Row Level Security, but plaintext rows reside in Postgres. Database administrators with service-role access can read stored text until a future E2EE milestone ships.',
            ),
            SizedBox(height: t.space12),
            const _DisclosureCard(
              title: 'Local device storage & backups',
              statusLabel: 'OS keystore + Android backup excluded',
              tone: DuoStatusTone.ok,
              icon: LucideIcons.lock,
              detail:
                  'Session tokens and device identifiers use Android Keystore via encrypted storage. Android cloud backup and device-to-device restore are disabled for DuoLink data.',
            ),
            SizedBox(height: t.space16),
            Text(
              'Note: Optional client-side E2EE (e.g., Double Ratchet / MLS with verifiable safety numbers) is explicitly deferred until after core messaging and calling reliability pass audit.',
              style: text.bodySmall?.copyWith(color: c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _DisclosureCard extends StatelessWidget {
  const _DisclosureCard({
    required this.title,
    required this.statusLabel,
    required this.tone,
    required this.icon,
    required this.detail,
  });

  final String title;
  final String statusLabel;
  final DuoStatusTone tone;
  final IconData icon;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = AppTokens.of(context);
    final text = Theme.of(context).textTheme;
    return Container(
      padding: EdgeInsets.all(t.space16),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(t.radius16),
        border: Border.all(color: c.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: text.titleMedium),
          SizedBox(height: t.space8),
          DuoStatusPill(icon: icon, label: statusLabel, tone: tone),
          SizedBox(height: t.space8),
          Text(
            detail,
            style: text.bodyMedium?.copyWith(color: c.textSecondary),
          ),
        ],
      ),
    );
  }
}
