# Android 支付后自动记账方案调研

> 调研日期：2026-12-12。决策范围是 Android 本地应用读取用户授权的支付/购物应用通知，并将明确的成功交易自动记账或送入待确认队列。

## 技术决策

首版采用 Flutter 界面配 Kotlin 原生 `NotificationListenerService`，用 Android 本机存储保留通知候选和流水。

- 通知监听是 Android 提供的跨应用通知接收接口。用户必须在系统通知访问设置中显式授权。通知监听服务可以收到发布、更新和移除事件。
- Flutter 适合快速实现跨页面记账界面。Kotlin 层直接接入通知 API，通过 MethodChannel 将权限状态和本地数据交给 Flutter。
- 通知模板不是支付服务的稳定公共数据 API。首版默认将金额、方向和来源都明确的成功通知直接记账，金额或方向不明确时跳过。用户可以关闭自动入账，让后续通知进入待确认队列。
- 首版解析与保存都在本机执行，不依赖网络、无障碍服务、短信权限或支付平台账号接口。

## 候选方案比较

| 方案 | 数据来源 | 用户授权与维护成本 | 首版决策 |
|---|---|---|---|
| `NotificationListenerService` | 通知标题、正文、分组文本、来源包名、发布时间 | 用户需在系统设置授予通知访问权；通知文案变化需维护规则 | 采用 |
| AccessibilityService | 当前界面的控件文本或页面内容 | 权限范围较大，页面改版会破坏解析，商店政策审查复杂 | 不采用 |
| 短信读取 | 银行或支付短信 | 涉及短信敏感权限和默认短信应用资格限制 | 不采用 |
| 读取支付 App 私有数据或非公开接口 | 可能获得结构化账单 | 第三方无通用公开接口，需依赖逆向或账号访问 | 不采用 |
| 通知后 OCR/自动点击 | 页面截图或页面文本 | 易受页面改版、锁屏、设备分辨率和权限影响 | 不作为首版依赖 |
| 用户导入账单文件 | 支付应用导出的 CSV/表格 | 用户需主动导出和选择文件，覆盖历史账单较好 | 规划中的补录能力 |

## 通知解析流程

当前实现只在包名白名单中寻找包含支付相关关键词的通知。来源包含微信 `com.tencent.mm`、支付宝 `com.eg.android.AlipayGphone`，以及若干常见购物/外卖应用的包名。第三方来源的包名可能随应用版本和地区变化，当前没有用户可编辑的来源管理界面。

解析器读取通知的 `EXTRA_TITLE`、`EXTRA_TEXT`、`EXTRA_BIG_TEXT`、`EXTRA_SUB_TEXT`、`EXTRA_SUMMARY_TEXT` 和 `EXTRA_TEXT_LINES`。金额按标签上下文选择并排除余额、优惠、订单号、时间等数字。失败、取消、等待付款和处理中等明确短语会被过滤。解析成功的通知保存来源包名、标题、正文、分值（整数分）、方向、通知时间、系统通知 key、去重 key 和审核状态。

金额没有可识别标签、多个同优先级金额冲突或方向无法判断时，当前策略是跳过候选。方向识别依赖中文关键词，尚未基于真实微信、支付宝、购物/外卖通知样本验证所有组合。

### 去重边界

- 通知中提供交易号时可以用来构造稳定业务键，但当前没有从真实模板提取通用交易号。
- 当前 fallback key 使用来源包名、金额、规范化通知全文和精确发布时间。相同时间戳与相同全文的两次交易存在合并歧义。
- 系统通知 key 可辅助识别同一通知的重复更新，但不是支付交易 ID。不同设备和应用版本的通知 ID 复用行为仍需真实样本验证。
- 不确定候选需要用户审核。单凭通知文字无法保证所有交易恰好一次。

## 本地分类

当前 Kotlin 和 Flutter 侧根据来源和通知文本中的固定关键词建议餐饮、交通、购物、娱乐、医疗、教育、住房或其他分类。用户可以在分类管理页维护自定义分类，并添加“商户关键词 → 分类”映射。映射保存在本地，匹配通知商户名、标题或正文时优先于固定关键词，若多个关键词命中则优先采用更长的关键词。自定义分类也可用于手动记账。待确认的自动候选分类在当前首版确认前不能编辑，也不会根据历史修正自动学习。

## 隐私、权限和发布考量

- Android 通知访问权和应用 `POST_NOTIFICATIONS` 权限是不同能力。前者用于读取其他应用通知，需用户在系统设置显式开启。
- 当前权限设置页面会显示授权状态并跳转系统设置。应用监听配置在代码中静态列出，未提供来源勾选或暂停开关。
- 当前通知原文和结构化数据保存在应用本地 SharedPreferences，不上传。应用目前没有提供导出、数据删除或原文过期设置。
- 如果面向应用商店发布，应依照目标商店的最新数据安全、显著披露、同意和敏感权限要求更新隐私说明，并实际测试审核流程。

## 当前架构

```text
Android NotificationListenerService (Kotlin)
        ↓ 包名过滤、通知字段提取和本地规则解析
SharedPreferences 候选队列
        ↓ MethodChannel
Flutter 账本首页、待确认、手动记账、分析和权限设置
        ↓ 自动入账或用户确认
同一 SharedPreferences 文件中的候选状态与账目提交
```

SharedPreferences 只用于首版验证。长期、高频、可编辑的账本适合迁移到 Room 或其他具备结构化查询与迁移能力的本地数据库。该迁移尚未实现。

## 验证状态

- `flutter analyze`、7 项 Flutter widget tests 和 Android debug APK 构建已通过。
- API 35 外置盘模拟器已授予并绑定通知监听服务。
- 临时包名为 `com.tencent.mm` 的测试桩发送了构造通知“消费成功，消费金额 ¥12.34 商户：测试咖啡店”。待确认模式已验证通知到达原生候选、首页显示待确认，以及确认后候选状态和流水被保存。自动入账模式会在后台原生服务中直接生成同一候选和流水，测试桩随后已卸载。
- 该测试证明 Android 通知接收和当前解析规则的本地闭环，不是微信或支付宝官方 App 的真实模板验证。
- 真机、不同 Android 厂商 ROM、通知分组、进程被杀恢复、支付宝及第三方购物/外卖通知均未完成端到端验证。

## 参考资料

- Android `NotificationListenerService` API，包含连接、通知发布与移除回调说明：https://developer.android.com/reference/android/service/notification/NotificationListenerService
- Android `Notification` API，包含标准通知 extras 字段：https://developer.android.com/reference/android/app/Notification
- Android `NotificationManager.isNotificationListenerAccessGranted` API：https://developer.android.com/reference/android/app/NotificationManager#isNotificationListenerAccessGranted(android.content.ComponentName)
- Google Play Protect 对通知监听等高风险能力的开发者说明：https://developers.google.com/android/play-protect/warning-dev-guidance
- Google Play 用户数据政策与敏感权限要求：https://support.google.com/googleplay/android-developer/answer/16558241
- 开源 Android 自动记账项目 WhereIsMyMoney，可用于对比用户侧实践，不作为官方 API 规范：https://github.com/FridayKoi/WhereIsMyMoney
- Android 通知分发示例项目 NotificationDispatcher，可用于对比通知监听实现，不作为支付文案规范：https://github.com/FWTCore/NotificationDispatcher

## 后续规划

先用真实设备采集脱敏后的微信、支付宝和第三方来源通知样本，提升金额标签、收支方向、交易号与重复通知解析的覆盖率。再实现待确认编辑、来源配置、用户分类规则、CSV 导出/恢复和 Kotlin parser 测试。若账本数据持续积累，再迁移到 Room。所有涉及通知权限和默认自动入账的发布版本仍需清楚解释读取目的、本地处理方式和关闭路径。
