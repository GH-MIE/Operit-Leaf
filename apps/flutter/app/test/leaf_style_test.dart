import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:operit2/core/proxy/generated/CoreProxyModels.g.dart' as core;
import 'package:operit2/ui/common/markdown/EnhancedTableBlock.dart';
import 'support/semantic_markdown_fixture.dart';
import 'package:operit2/ui/leaf/LeafDrawer.dart';
import 'package:operit2/ui/leaf/LeafSettings.dart';
import 'package:operit2/ui/leaf/LeafStyle.dart';

Finder control(String label) => find.byWidgetPredicate(
  (widget) => widget is LeafTap && widget.label == label,
);
final conversation = core.ChatHistoryListItem(
  id: 'a',
  title: '限流测试',
  group: null,
  parentChatId: null,
  updatedAt: '1',
  displayOrder: 0,
  messageCount: 0,
  workspaceId: null,
  workspaceName: null,
  locked: false,
  pinned: false,
);

void main() {
  test('sample palette, geometry and motion remain exact', () {
    final palette = [
      LeafStyle.surface,
      LeafStyle.on,
      LeafStyle.on2,
      LeafStyle.on3,
      LeafStyle.s1,
      LeafStyle.s2,
      LeafStyle.s3,
    ];
    expect(palette, [
      const Color(0xFFFFFFFF),
      const Color(0xFF000000),
      const Color(0xFF5C5C5C),
      const Color(0xFF767676),
      const Color(0xFFF6F6F6),
      const Color(0xFFECECEC),
      const Color(0xFFE0E0E0),
    ]);
    expect([LeafStyle.rl, LeafStyle.rx, LeafStyle.rf], [15, 25, 995]);
    expect(LeafStyle.motionCurve, const Cubic(0.2, 0, 0, 1));
    expect(LeafStyle.emphasisCurve, const Cubic(0.05, 0.7, 0.1, 1));
    expect(
      [LeafStyle.motion200.inMilliseconds, LeafStyle.motion250.inMilliseconds],
      [200, 250],
    );
  });

  testWidgets('header keeps sample title and back behavior', (tester) async {
    var backs = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LeafHeader(title: '设置', onBack: () => backs++),
        ),
      ),
    );
    final style = tester.widget<Text>(find.text('设置')).style!;
    expect((style.fontSize, style.fontWeight), (20, FontWeight.w700));
    await tester.tap(control('返回'));
    expect(backs, 1);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: LeafHeader(title: '限流测试')),
      ),
    );
    expect(control('返回'), findsNothing);
  });

  testWidgets('all seven settings retain independent routes', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(395, 1245);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final selected = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LeafSettings(onBack: () {}, onSelect: selected.add),
        ),
      ),
    );
    expect(LeafSettings.groups.length, 7);
    for (final (_, label) in LeafSettings.groups) {
      await tester.tap(find.byKey(ValueKey('leaf-settings-card-$label')));
    }
    expect(selected, [for (final (_, label) in LeafSettings.groups) label]);
  });

  testWidgets('drawer retains safe menus, group folding and pinned footer', (
    tester,
  ) async {
    var created = 0, plugins = 0, settings = 0;
    final renamed = <String>[], deleted = <String>[], switched = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LeafDrawer(
            conversations: [conversation],
            selected: 'a',
            onSessionTap: switched.add,
            onNewChat: () => created++,
            onRenameChat: (item) => renamed.add(item.id),
            onDeleteChat: (item) => deleted.add(item.id),
            onPluginsTap: () => plugins++,
            onSettingsTap: () => settings++,
          ),
        ),
      ),
    );
    expect(find.text('新建会话'), findsNothing);
    await tester.tap(control('分组菜单'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('新建会话'));
    await tester.pumpAndSettle();
    expect(created, 1);
    await tester.tap(control('会话菜单'));
    await tester.pumpAndSettle();
    expect(find.text('删除会话'), findsOneWidget);
    expect(deleted, isEmpty);
    await tester.tap(find.text('重命名会话'));
    await tester.pumpAndSettle();
    expect(renamed, ['a']);
    await tester.tap(find.text('限流测试'));
    expect(switched, ['a']);
    await tester.tap(control('收起分组'));
    await tester.pumpAndSettle();
    expect(find.text('限流测试'), findsNothing);
    await tester.tap(find.text('插件'));
    await tester.tap(find.text('设置'));
    expect((plugins, settings), (1, 1));
    await tester.tap(control('展开分组'));
    await tester.pumpAndSettle();
    expect(find.text('限流测试'), findsOneWidget);
  });

  testWidgets('Agent tables do not require the legacy theme scope', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EnhancedTableBlock(
            tableText: '| 名称 | 数量 |\n| --- | --- |\n| 工具 | 15 |',
            textColor: Colors.black,
            splitMarkdownContent: (text) async => semanticMarkdownEvents(text),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Table), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('drawer stays responsive rather than fixed width', () {
    expect(LeafDrawer.widthFor(300), closeTo(264, 0.01));
    expect(LeafDrawer.widthFor(380), closeTo(334.4, 0.01));
    expect(LeafDrawer.widthFor(500), 335);
  });
}
