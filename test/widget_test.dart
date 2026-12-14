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
    expect(find.text('本周花销'), findsOneWidget);
    expect(find.text('有一笔待确认'), findsOneWidget);
    expect(find.text('盒马鲜生'), findsOneWidget);
    expect(find.text('确认记账'), findsOneWidget);
  });

  testWidgets('本周花销按交易日期汇总支出并扣除退款', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1080, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final today = DateUtils.dateOnly(DateTime.now());
    final weekStart = DateTime(
      today.year,
      today.month,
      today.day - today.weekday + 1,
    );
    final todayAt = DateTime(today.year, today.month, today.day, 12);
    final yesterdayAt = weekStart.add(const Duration(days: 1));
    final priorWeekAt = weekStart.subtract(const Duration(days: 1));
    final entries = [
      LedgerEntry(
        merchant: '本日午餐',
        amount: 34,
        category: '餐饮',
        time: '今天 12:00',
        channel: '支付宝',
        source: EntrySource.manual,
        timeEpochMillis: todayAt.millisecondsSinceEpoch,
      ),
      LedgerEntry(
        merchant: '本日退款',
        amount: 6,
        category: '购物',
        time: '今天 09:00',
        channel: '支付宝',
        source: EntrySource.manual,
        type: EntryType.refund,
        timeEpochMillis: DateTime(
          today.year,
          today.month,
          today.day,
          9,
        ).millisecondsSinceEpoch,
      ),
      LedgerEntry(
        merchant: '昨日车费',
        amount: 25,
        category: '交通',
        time: '昨天 18:00',
        channel: '支付宝',
        source: EntrySource.manual,
        timeEpochMillis: DateTime(
          yesterdayAt.year,
          yesterdayAt.month,
          yesterdayAt.day,
          18,
        ).millisecondsSinceEpoch,
      ),
      LedgerEntry(
        merchant: '本周收入',
        amount: 900,
        category: '其他',
        time: '今天 08:00',
        channel: '手动添加',
        source: EntrySource.manual,
        type: EntryType.income,
        timeEpochMillis: DateTime(
          today.year,
          today.month,
          today.day,
          8,
        ).millisecondsSinceEpoch,
      ),
      LedgerEntry(
        merchant: '上周消费',
        amount: 300,
        category: '购物',
        time: '上周',
        channel: '支付宝',
        source: EntrySource.manual,
        timeEpochMillis: priorWeekAt.millisecondsSinceEpoch,
      ),
      LedgerEntry(
        merchant: '待确认支出',
        amount: 200,
        category: '购物',
        time: '今天 07:00',
        channel: '支付宝',
        source: EntrySource.automatic,
        pending: true,
        timeEpochMillis: DateTime(
          today.year,
          today.month,
          today.day,
          7,
        ).millisecondsSinceEpoch,
      ),
    ];

    await tester.pumpWidget(MyApp(initialEntries: entries));

    expect(find.text('本周花销'), findsOneWidget);
    expect(find.text('¥53.00'), findsOneWidget);
    expect(find.textContaining(' — '), findsOneWidget);
    expect(find.byTooltip('¥28.00'), findsOneWidget);
    expect(find.byTooltip('¥25.00'), findsOneWidget);
    expect(find.text('本日退款'), findsOneWidget);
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

    await tester.drag(
      find.byType(CustomScrollView).first,
      const Offset(0, -1100),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('编辑记录'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), '20.00');
    await tester.enterText(find.byType(TextField).at(1), '超市');
    await tester.enterText(find.byType(TextField).at(2), '日用品');
    await tester.ensureVisible(find.text('保存修改'));
    await tester.tap(find.text('保存修改'));
    await tester.pumpAndSettle();

    expect(find.text('超市'), findsOneWidget);
    expect(find.text('昨天 19:20 · 自动识别'), findsOneWidget);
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

  testWidgets('分析页没有历史流水时只列出今年和去年', (tester) async {
    final currentYear = DateTime.now().year;
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('分析'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('选择分析月份'));
    await tester.pumpAndSettle();

    final yearChips = find.descendant(
      of: find.byKey(const ValueKey('analysis-year-strip')),
      matching: find.byType(ChoiceChip),
    );
    expect(
      tester.widgetList<ChoiceChip>(yearChips).map((chip) {
        return (chip.label as Text).data;
      }),
      ['$currentYear年', '${currentYear - 1}年'],
    );
  });

  testWidgets('分析页可以滑动选择无流水年份和更早的历史月份', (tester) async {
    final now = DateTime.now();
    final emptyYear = now.year - 1;
    final olderYear = now.year - 12;
    const currentEntry = LedgerEntry(
      merchant: '当月消费',
      amount: 25,
      category: '餐饮',
      time: '刚刚',
      channel: '支付宝',
      source: EntrySource.manual,
    );
    final olderEntry = LedgerEntry(
      merchant: '多年以前',
      amount: 40,
      category: '购物',
      time: '3月4日 12:00',
      channel: '手动添加',
      source: EntrySource.manual,
      timeEpochMillis: DateTime(olderYear, 3, 4, 12).millisecondsSinceEpoch,
    );
    await tester.pumpWidget(MyApp(initialEntries: [currentEntry, olderEntry]));
    await tester.tap(find.text('分析'));
    await tester.pumpAndSettle();

    final picker = find.byTooltip('选择分析月份');
    final yearStrip = find.byKey(const ValueKey('analysis-year-strip'));
    expect(find.text('¥25.00'), findsWidgets);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    expect(find.text('选择年月'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, '$emptyYear年'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, '12月'));
    await tester.pumpAndSettle();

    expect(find.text('$emptyYear年12月'), findsOneWidget);
    expect(find.text('¥0.00'), findsNWidgets(2));
    expect(find.text('确认或添加支出后，这里会显示分类排行'), findsOneWidget);
    expect(find.text('确认或添加支出后，这里会显示支付渠道'), findsOneWidget);

    await tester.tap(picker);
    await tester.pumpAndSettle();
    final olderYearChip = find.widgetWithText(ChoiceChip, '$olderYear年');
    expect(olderYearChip.hitTestable(), findsNothing);
    final yearList = find.descendant(
      of: yearStrip,
      matching: find.byType(Scrollable),
    );
    await tester.scrollUntilVisible(
      olderYearChip.hitTestable(),
      240,
      scrollable: yearList,
    );
    await tester.pumpAndSettle();
    await tester.tap(olderYearChip);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, '3月'));
    await tester.pumpAndSettle();
    expect(find.text('$olderYear年3月'), findsOneWidget);
    expect(find.text('¥40.00'), findsNWidgets(3));

    await tester.tap(picker);
    await tester.pumpAndSettle();
    expect(
      tester.widget<ChoiceChip>(olderYearChip.hitTestable()).selected,
      isTrue,
    );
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

    await tester.tap(find.byTooltip('返回'));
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

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, '商户映射'), findsOneWidget);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('手动记账后新增记录', (tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    expect(find.text('交易时间'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, '金额'), '35.5');
    await tester.enterText(
      find.widgetWithText(TextField, '商户 / 用途（必填）'),
      '咖啡店',
    );
    await tester.ensureVisible(find.text('保存记录'));
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();

    expect(find.text('请输入有效金额'), findsNothing);
    expect(find.text('请填写商户或用途'), findsNothing);
    expect(find.text('已添加到本月账本'), findsOneWidget);
  });

  testWidgets('补记上月支出按选定日期和时间保存并计入上月', (tester) async {
    const channel = MethodChannel(
      'com.waitylyou.keep_accounts_app/notifications',
    );
    Map<dynamic, dynamic>? savedEntry;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'saveLedgerEntries') return null;
      savedEntry = ((call.arguments as Map)['entries'] as List).single as Map;
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final now = DateTime.now();
    final transactionTime = DateTime(now.year, now.month - 1, 15, 18, 30);
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '金额'), '35.50');
    await tester.enterText(
      find.widgetWithText(TextField, '商户 / 用途（必填）'),
      '上月午餐',
    );
    await tester.tap(find.byTooltip('选择日期'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('上个月'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('选择时间'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('切换到文本输入模式'));
    await tester.pumpAndSettle();
    final clockFields = find.descendant(
      of: find.byType(TimePickerDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(clockFields.at(0), '18');
    await tester.enterText(clockFields.at(1), '30');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('保存记录'));
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();
    expect(
      savedEntry?['timeEpochMillis'],
      transactionTime.millisecondsSinceEpoch,
    );
    final month = '${transactionTime.year}年${transactionTime.month}月';
    expect(find.text('已添加到$month账本'), findsOneWidget);

    await tester.tap(find.text('分析'));
    await tester.pumpAndSettle();
    expect(find.text('¥35.50'), findsNothing);
    await tester.tap(find.byTooltip('选择分析月份'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(ChoiceChip, '${transactionTime.year}年'),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(OutlinedButton, '${transactionTime.month}月'),
    );
    await tester.pumpAndSettle();
    expect(find.text(month), findsOneWidget);
    expect(find.text('¥35.50'), findsNWidgets(3));
  });

  testWidgets('商户必填错误显示在商户字段旁，备注保持可选', (tester) async {
    await tester.pumpWidget(const MyApp());

    await tester.tap(find.text('记一笔'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '金额'), '12');
    await tester.ensureVisible(find.text('保存记录'));
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();

    expect(find.text('请填写商户或用途'), findsOneWidget);
    expect(
      find.byWidgetPredicate((widget) {
        return widget is TextField &&
            widget.decoration?.errorText == '请填写商户或用途';
      }),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextField, '商户 / 用途（必填）'),
      '面包店',
    );
    await tester.pump();
    expect(find.text('请填写商户或用途'), findsNothing);
    await tester.ensureVisible(find.text('保存记录'));
    await tester.tap(find.text('保存记录'));
    await tester.pumpAndSettle();
    expect(find.text('已添加到本月账本'), findsOneWidget);
  });
}
