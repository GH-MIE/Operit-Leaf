import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:operit2/data/preferences/UserPreferencesManager.dart';
import 'package:operit2/l10n/generated/app_localizations.dart';
import 'package:operit2/ui/features/settings/about/AboutOperitScreen.dart';
import 'package:operit2/ui/theme/OperitTheme.dart';

void main() {
  testWidgets('about page displays acknowledgement only', (tester) async {
    await _pumpAbout(tester);
    await tester.pumpAndSettle();

    expect(find.text('致谢'), findsOneWidget);
    expect(
      find.text('Operit Leaf 的全部核心能力来自上游项目 Operit2，感谢 AAswordman 及其贡献者的开源工作。'),
      findsOneWidget,
    );
    expect(find.text('项目源码'), findsNothing);
    expect(find.text('官方网站'), findsNothing);
    expect(find.text('Wiki'), findsNothing);
    expect(find.text('QQ 频道'), findsNothing);
    expect(find.text('开源许可证'), findsNothing);
    expect(find.text('版本 2.0.0+15'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpAbout(WidgetTester tester) {
  final dispatcher = tester.binding.platformDispatcher;
  dispatcher.localesTestValue = const [Locale('zh')];
  addTearDown(dispatcher.clearLocalesTestValue);
  return tester.pumpWidget(
    OperitTheme(
      initialThemePreferenceSnapshot:
          UserPreferencesManager.defaultThemePreferenceSnapshot,
      initialThemeIsReady: false,
      unconfiguredChildEnabled: true,
      hostInteractionHostsEnabled: false,
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const AboutOperitScreen(),
      ),
    ),
  );
}
