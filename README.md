# 小账本

Flutter + Kotlin Android 应用。通过 Android `NotificationListenerService` 读取用户授权的微信、支付宝及部分购物/外卖应用通知，在设备本地解析支付候选，并在账本首页呈现待确认记录。手工流水和已确认的自动流水保存在本机。

## 开发运行

```bash
flutter pub get
flutter analyze
flutter test
flutter run
```

## 构建 APK

构建通用调试包：

```bash
flutter build apk --debug
```

构建仅包含 `arm64-v8a` 的 Release 包。

```bash
flutter build apk --release --target-platform android-arm64
out=build/app/outputs/flutter-apk
cp "$out/app-release.apk" "$out/keep-accounts.apk"
python3 scripts/create_update_manifest.py "$out/keep-accounts.apk" \
  --aapt "$ANDROID_HOME/build-tools/36.0.0/aapt" \
  --output "$out/update.json"
```

APK 输出在 `build/app/outputs/flutter-apk/`，适用于支持 `arm64-v8a` 的设备。Release 包使用稳定的自签名证书，版本码在已有安装上持续递增。`android/key.properties` 和 `android/keystore/keep-accounts-release.jks` 已加入忽略规则，不会提交。首次配置时需安全备份 keystore，并避免重建密钥。

打包、签名校验和 GitHub 发布见项目内的 [keep-accounts-release Skill](.agents/skills/keep-accounts-release/SKILL.md)。应用内更新和旧版账本迁移见 [Android 更新方案](docs/android-app-updates.md)。

## 开启支付通知识别

1. 安装 APK 并打开应用。
2. 进入“设置”，开启“支付通知读取”。
3. 在 Android 系统页面授予“小账本支付通知读取”权限。
4. 返回应用，默认会将金额、方向和来源都明确的支付成功通知直接加入账本。若希望逐笔审核，可在设置中关闭“自动入账”，后续通知会进入待确认卡片。

首版会监听微信、支付宝以及部分购物/外卖应用的支付通知，候选和自动流水在本机解析并保存。金额或收支方向不明确、或通知表示失败/取消/处理中时会被跳过。自动入账开关默认开启，只影响之后收到的通知，已有待确认记录不会自动迁移。关闭自动入账后，用户可以逐笔确认或忽略；手动记账不依赖通知访问权限。通知正文可能含商户、金额等敏感信息，只保存在本机账本中，不会上传。

确认自动候选时，原生层会在一次本地提交中同时更新候选状态和账目，降低应用中断造成的漏记风险。账本数据保存在 Android 本地 SharedPreferences，适合首版验证；持续长期使用可迁移到 Room 数据库。

设置中的“分类管理”可添加和删除自定义分类，内置分类保留不可删除。手动记账会使用当前分类列表。“商户映射”支持设置关键词和分类，自动入账时优先匹配商户名称、支付通知标题或正文，多个关键词命中时采用较长匹配。分类和映射均保存在设备本地。

## Android 模拟器

外置盘模拟器配置、启动命令和已知限制见 [docs/android-emulator.md](docs/android-emulator.md)。调研文档见 [docs/research-payment-capture.md](docs/research-payment-capture.md)，界面设计见 [docs/ui-design.md](docs/ui-design.md)。

API 35 外置盘模拟器用于安装启动验证，通知监听组件已确认授权并连接。临时包名测试已验证 ¥12.34 通知捕获、待确认展示、确认后持久化，以及 Flutter 未运行时自动入账。关闭自动入账后，新的通知会保存为待确认候选且不会创建流水。最新调试构建已通过通知链路复验，Release 构建也已完成。真实微信、支付宝和第三方应用通知模板仍需在安卓真机验证。

## 后台通知接收

支付通知通过 Android 系统绑定的 `NotificationListenerService` 接收，不依赖 Flutter 页面持续运行。设置页显示系统授权、监听连接回调、最近一次连接和最近候选通知，并提供通知权限、应用信息、电池设置入口。各品牌的后台自启动和省电排查路径见 [docs/android-background.md](docs/android-background.md)。

Android 会负责在普通进程回收后恢复已授权的通知监听服务。强制停止应用会暂停应用组件，需用户再次启动应用。系统没有把断线期间的历史通知批量补发给监听器，自动补录可能重复入账，因此当前不会静默导入旧通知。厂商 ROM 的自启动、后台冻结策略仍须在目标真机验证，界面提供诊断与恢复指引，不承诺绕过系统限制。
