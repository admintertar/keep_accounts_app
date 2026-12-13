import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:keep_accounts_app/main.dart';

void main() {
  const pendingEntry = LedgerEntry(
    merchant: '盒马鲜生',
    amount: 86.50,
    category: '餐饮',
    time: '今天 12:24',
    channel: '支付宝',
    source: EntrySource.automatic,
    pending: true,
  );

  testWidgets('账本首页展示概览与待确认记录', (tester) async {
    await tester.pumpWidget(const MyApp(initialEntries: [pendingEntry]));

    expect(find.text('我的账本'), findsOneWidget);
    expect(find.text('本月支出'), findsOneWidget);
    expect(find.text('有一笔待确认'), findsOneWidget);
    expect(find.text('盒马鲜生'), findsOneWidget);
    expect(find.text('确认记账'), findsOneWidget);
  });

  testWidgets('可以确认自动识别记录并从待确认队列移除', (tester) async {
    await tester.pumpWidget(const MyApp(initialEntries: [pendingEntry]));

    await tester.tap(find.text('确认记账'));
    await tester.pumpAndSettle();

    expect(find.text('有一笔待确认'), findsNothing);
    expect(find.text('已确认记账 · 盒马鲜生'), findsOneWidget);
  });

  testWidgets('可以编辑已入账记录并保留原时间和来源', (tester) async {
    const channel = MethodChannel(
      'com.waitylyou.keep_accounts_app/notifications',
    );
    Map<String, dynamic>? savedEntry;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'saveLedgerEntries') {
            final entries = (call.arguments as Map)['entries'] as List<dynamic>;
            savedEntry = Map<String, dynamic>.from(entries.single as Map);
            return true;
          }
          return null;
        });

    const entry = LedgerEntry(
      merchant: '便利店',
      amount: 12.50,
      category: '购物',
      time: '昨天 19:20',
      channel: '支付宝',
      source: EntrySource.automatic,
      candidateKey: 'payment-123',
      id: 'payment-123',
      note: '矿泉水',
    );
    await tester.pumpWidget(const MyApp(initialEntries: [entry]));

    await tester.tap(find.byTooltip('编辑记录'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '20.00');
    await tester.enterText(find.byType(TextField).at(1), '超市');
    await tester.enterText(find.byType(TextField).at(2), '日用品');
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();

    expect(find.text('超市'), findsOneWidget);
    expect(find.text('昨天 19:20'), findsOneWidget);
    expect(find.text('自动识别'), findsOneWidget);
    expect(find.text('-¥20.00'), findsOneWidget);
    expect(find.text('记录已更新'), findsOneWidget);
    expect(savedEntry, isNotNull);
    expect(savedEntry!['id'], 'payment-123');
    expect(savedEntry!['candidateKey'], 'payment-123');
    expect(savedEntry!['time'], '昨天 19:20');
    expect(savedEntry!['channel'], '支付宝');
    expect(savedEntry!['source'], 'automatic');
    expect(savedEntry!['merchant'], '超市');
    expect(savedEntry!['amount'], 20.0);
    expect(savedEntry!['note'], '日用品');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('可以切换分析与设置页面', (tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('分析'));
    await tester.pumpAndSettle();
    expect(find.text('看见每一笔钱的去向'), findsOneWidget);
    expect(find.text('分类排行'), findsOneWidget);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('让小账本更懂你的习惯'), findsOneWidget);
    expect(find.text('支付通知读取'), findsOneWidget);
  });

  testWidgets('设置页可以查询 GitHub 最新版本', (tester) async {
    const channel = MethodChannel(
      'com.waitylyou.keep_accounts_app/notifications',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'checkForAppUpdate') {
            return {'status': 'current', 'available': false};
          }
          return null;
        });

    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.tap(find.text('点击检查 GitHub 最新版本'));
    await tester.pumpAndSettle();

    expect(find.text('已是最新版本'), findsOneWidget);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('可以选择自动入账或逐笔确认', (tester) async {
    const channel = MethodChannel(
      'com.waitylyou.keep_accounts_app/notifications',
    );
    var autoRecordEnabled = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'isAutoRecordEnabled') return autoRecordEnabled;
          if (call.method == 'setAutoRecordEnabled') {
            autoRecordEnabled = call.arguments as bool;
            return true;
          }
          return null;
        });

    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();

    expect(find.text('后续成功通知直接入账；已有待确认记录保持原状态'), findsOneWidget);
    final autoRecordSwitch = find.descendant(
      of: find.widgetWithText(ListTile, '自动入账'),
      matching: find.byType(Switch),
    );
    expect(tester.widget<Switch>(autoRecordSwitch).value, isTrue);

    await tester.tap(autoRecordSwitch);
    await tester.pumpAndSettle();

    expect(find.text('后续通知进入待确认队列；已有记录保持原状态'), findsOneWidget);
    expect(tester.widget<Switch>(autoRecordSwitch).value, isFalse);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('分类管理可以新增并删除自定义分类', (tester) async {
    const channel = MethodChannel(
      'com.waitylyou.keep_accounts_app/notifications',
    );
    final categories = <String>['餐饮', '交通', '购物', '娱乐', '医疗', '教育', '住房', '其他'];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'isAutoRecordEnabled':
              return true;
            case 'listCategories':
              return List<String>.of(categories);
            case 'saveCategories':
              categories
                ..clear()
                ..addAll(List<String>.from(call.arguments as List));
              return true;
            default:
              return null;
          }
        });

    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -420));
    await tester.pumpAndSettle();
    await tester.tap(find.text('分类管理'));
    await tester.pumpAndSettle();

    expect(find.text('分类管理'), findsWidgets);
    expect(find.text('餐饮'), findsOneWidget);
    expect(find.text('交通'), findsOneWidget);

    await tester.tap(find.text('添加分类'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '宠物');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('宠物'), findsOneWidget);
    expect(categories, contains('宠物'));

    final customCategory = find.ancestor(
      of: find.text('宠物'),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(
        of: customCategory,
        matching: find.byIcon(Icons.delete_outline_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('宠物'), findsNothing);
    expect(categories, isNot(contains('宠物')));

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, 800));
    await tester.pumpAndSettle();
    expect(find.text('让小账本更懂你的习惯'), findsOneWidget);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('商户映射可以保存并删除关键词映射', (tester) async {
    const channel = MethodChannel(
      'com.waitylyou.keep_accounts_app/notifications',
    );
    final mappings = <Map<String, String>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          switch (call.method) {
            case 'isAutoRecordEnabled':
              return true;
            case 'listCategories':
              return <String>['餐饮', '交通', '购物', '娱乐', '医疗', '教育', '住房', '其他'];
            case 'listMerchantMappings':
              return mappings
                  .map((mapping) => Map<String, String>.of(mapping))
                  .toList();
            case 'saveMerchantMappings':
              mappings
                ..clear()
                ..addAll(
                  (call.arguments as List).map(
                    (mapping) => Map<String, String>.from(mapping as Map),
                  ),
                );
              return true;
            default:
              return null;
          }
        });

    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    final settingsList = find.byType(ListView).last;
    await tester.drag(settingsList, const Offset(0, -360));
    await tester.pumpAndSettle();
    final merchantMappingTile = find.ancestor(
      of: find.text('商户映射'),
      matching: find.byType(ListTile),
    );
    await tester.tap(merchantMappingTile);
    await tester.pumpAndSettle();

    expect(find.text('商户映射'), findsWidgets);
    await tester.tap(find.text('添加映射'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '商户关键词'), '星巴克');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('餐饮').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('星巴克'), findsOneWidget);
    expect(find.text('自动分类为 餐饮'), findsOneWidget);
    expect(mappings, hasLength(1));
    expect(mappings.single['keyword'], '星巴克');
    expect(mappings.single['category'], '餐饮');

    final mappingTile = find.ancestor(
      of: find.text('星巴克'),
      matching: find.byType(ListTile),
    );
    await tester.tap(
      find.descendant(
        of: mappingTile,
        matching: find.byIcon(Icons.delete_outline_rounded),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('星巴克'), findsNothing);
    expect(mappings, isEmpty);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, '商户映射'), findsOneWidget);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('手动记账后新增记录', (tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    expect(find.text('记录当下，账目更清楚'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, '金额'), '35.5');
    await tester.enterText(find.widgetWithText(TextField, '商户 / 用途'), '咖啡店');
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();

    expect(find.text('请输入有效金额'), findsNothing);
    expect(find.text('请填写商户或备注'), findsNothing);
    expect(find.text('已添加到本月账本'), findsOneWidget);
  });
}
