import 'package:flutter/material.dart';
import 'package:operit2/l10n/AppLocalization.dart';

import '../components/SettingsSatinControls.dart';

class AboutOperitScreen extends StatelessWidget {
  const AboutOperitScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: SatinSectionCard(
            title: l10n.aboutAcknowledgementTitle,
            icon: Icons.favorite_border_rounded,
            children: <Widget>[
              Text(
                l10n.aboutAcknowledgementDescription,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
