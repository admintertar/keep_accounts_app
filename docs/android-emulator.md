# 外置硬盘 Android 模拟器

已在外置硬盘配置 Android 15（API 35）Pixel 6 模拟器。

- Android SDK：`/Volumes/DATA/develop/android-sdk`
- AVD 目录：`/Volumes/DATA/develop/android-avd`
- AVD 名称：`KeepAccounts_API35`
- 系统镜像：`system-images;android-35;google_apis;arm64-v8a`
- 模拟器版本：37.3.10
- 验证设备：`emulator-5554`，`sys.boot_completed=1`

## 启动

```bash
export ANDROID_SDK_ROOT=/Volumes/DATA/develop/android-sdk
export ANDROID_AVD_HOME=/Volumes/DATA/develop/android-avd
"$ANDROID_SDK_ROOT/emulator/emulator" -avd KeepAccounts_API35 -no-snapshot -no-audio
```

调试 APK：

```bash
flutter build apk --debug
"$ANDROID_SDK_ROOT/platform-tools/adb" install -r build/app/outputs/flutter-apk/app-debug.apk
```

模拟器首次创建会在 AVD 目录分配约 6 GB 用户数据盘。Android SDK 和 system image 均在外置盘。`/Users/ping/develop` 是指向 `/Volumes/DATA/develop` 的符号链接。

通知读取可在应用内进入“设置 → 支付通知读取”后打开 Android 的通知访问设置并授权。模拟器上已确认通知监听组件获授权并绑定。系统 `cmd notification post` 的来源包名是 `com.android.shell`，会被支付来源过滤器拒绝。可为微信、支付宝、美团外卖和淘宝构建同包名的临时测试桩，发布模拟通知后由真实监听服务接收，再从 `run-as com.waitylyou.keep_accounts_app cat shared_prefs/payment_notifications.xml` 检查候选的 `sourcePackage`、`amountCents`、`direction` 和 `status`。测试完卸载测试桩。此方法验证系统监听与当前解析规则，不替代真实应用通知模板的真机验证。
