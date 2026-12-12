# 小账本 Android 首版实现记录与后续计划

## 首版技术决策

- **Flutter 3.35 / Dart 3.9** 实现账本、待确认、手动录入、分析和设置界面。
- **Kotlin `NotificationListenerService`** 读取通知并在原生层按包名、支付词、交易方向和金额标签识别候选。
- **MethodChannel** 连接 Flutter 与 Android 原生权限状态、候选读取、状态更新和本地保存操作。
- **Android SharedPreferences** 在设备本地保存最多 100 条已处理候选及账本流水。自动入账或确认通知候选时，候选状态和流水在同一个 preferences 文件里用一次同步 `commit()` 提交。
- 自动入账默认开启。金额、方向和来源都明确的成功通知由原生服务直接记账。关闭开关后，之后的通知进入待确认队列，已有待确认记录保持原状态。

## 已实现与验证

- 账本首页展示本月支出、收入、结余、最近流水和待确认卡片。支持手动记账、自动入账、确认候选和忽略候选。
- 分析页显示本月支出、日均支出、分类排行和支付渠道统计。当前“较上月”显示占位符，月份选择器尚未提供切换行为。
- 设置页可查询并跳转到 Android 通知访问权限。分类管理支持查看内置分类及增删自定义分类，商户映射支持维护本地关键词到分类的规则，并参与通知分类建议与 Android 自动入账。导入导出目前仍是展示入口。
- 通知包名白名单包含微信、支付宝以及部分美团/饿了么、京东、淘宝、拼多多、抖音和苏宁包名。通知内容在本机解析和保存，不上传。
- 后台通知接收继续使用 Android 系统绑定的 `NotificationListenerService`，无需 Flutter 常驻页面或自建前台服务。应用记录真实的连接和断开回调、最近接收候选的通知发布时间，并在设置页提供连接状态、通知权限详情、应用信息和电池优化设置入口。
- Android 13 及以上使用通知访问详情页，旧系统回退到权限列表；Android 8.1 以下通过安全设置中的完整组件名查询授权。状态区分已授权、当前进程确认连接、收到断开回调和仅有历史连接记录。
- 系统负责普通进程回收后的 listener 重连。`requestRebind()` 受限于此前调用 `requestUnbind()` 等场景，且授权仍为 enabled 时调用可能无效，因此不做自动反复重绑。用户恢复按钮刷新连接诊断并在必要时打开授权页面，提示用户关闭后重新启用通知访问。
- 强制停止需用户重新启动应用。断线期间发布且仍留在通知栏中的旧通知不会作为新 `onNotificationPosted()` 回调自动补发，因此本版本不做静默历史通知补录。国产 ROM 自启动和后台省电的排查路径见 [android-background.md](../android-background.md)，仍需目标真机验证。
- Flutter `analyze`、7 项 widget tests 和 Android debug APK 构建通过。
- API 35 外置盘模拟器使用临时 `com.tencent.mm` 测试桩发布 ¥12.34 消费通知。待确认模式已验证原生候选读回、首页待确认显示、确认后的候选和账目持久化。自动入账模式已在 Flutter Activity 未运行时验证后台写入和设置持久化。关闭自动入账后，后续通知生成 `PENDING` 候选且没有对应流水。该测试只证明捕获管线对构造通知有效，不代表真实微信通知模板已验证。

## 尚未实现的产品能力

- 在待确认前编辑商户、金额、时间、收支方向和分类。
- 可配置来源应用和规则反馈学习。
- 商户关键词映射和自定义分类目前只影响新的自动流水及 Flutter 待确认候选建议，不会追溯修改已保存的账目。
- 全流水搜索、月份切换、趋势图、与上月比较、明细页和撤销。
- CSV/Excel 导入导出、备份、单条/全量删除和原文保留期设置。
- 使用 Room/Drift 替换 JSON SharedPreferences 的长期账本存储。
- Kotlin parser/store 的独立单元测试和真实微信、支付宝、购物/外卖 App 真机语料验证。

## 验收命令

在项目根目录执行：

```bash
flutter analyze
flutter test
flutter build apk --debug
flutter build apk --release --split-per-abi
```

外置盘 SDK、AVD 路径和模拟器验证条件见 [android-emulator.md](../android-emulator.md)。方案调研见 [research-payment-capture.md](../research-payment-capture.md)，当前 UI 和后续设计目标见 [ui-design.md](../ui-design.md)。
