# Android 后台通知排查

## 漏记时先看通知栏

1. 支付后下拉通知栏，确认支付应用确实发出了含交易信息的系统通知。若通知缺失，先检查支付应用自己的消息提醒、系统通知权限和支付相关通知类别。仅在支付应用界面显示的支付结果，小账本的通知监听服务无法读取。[Android 通知设置](https://support.google.com/android/answer/9079661?hl=zh-Hans)
2. 在小账本的「设置 → 支付通知读取」确认系统授权。若 Android 13 及以上版本将侧载 APK 的通知访问标为「受限设置」，确认安装包来源可信后，可在小账本的系统应用信息页右上角选择「允许受限设置」，再回去授予通知访问。[Android 受限设置说明](https://support.google.com/android/answer/12623953?hl=zh-Hans)
3. 如果支付通知已显示、通知访问也已开启，但息屏或清理后台后才发生漏记，检查下表中针对小账本的后台设置。修改单个应用的设置后重复测试，方便确认是哪项设置产生影响。

## 厂商设置入口

路径来自厂商文档所覆盖的机型和系统版本。菜单名称可能随地区和系统更新而变化。找不到时可以在系统设置内按表中的关键词搜索。

| 品牌和系统 | 自启动和后台设置 | 厂商资料 |
| --- | --- | --- |
| 小米 / Redmi，澎湃 OS 和部分 MIUI | 在「设置」搜索「后台自启动」或「自启动」，找到小账本。若后台漏记，检查「设置 → 省电与电池 → 应用智能省电」中的小账本，按需选择「无限制」。部分版本在应用信息页显示为「省电策略」。 | [澎湃 OS 自启动说明](https://dev.mi.com/xiaomihyperos/documentation/detail?pId=1624) · [小米后台自启动路径](https://www.mi.com/global/support/faq/details/KA-497677/) · [小米应用智能省电说明](https://dev.mi.com/distribute/doc/details?pId=1628) |
| 华为，EMUI 和兼容 Android 的 HarmonyOS 4.x 及以下 | 在「设置」搜索「应用启动管理」，关闭小账本的「自动管理」，检查「允许自启动」「允许关联启动」「允许后台活动」。若还会在息屏后被清理，搜索「电池优化」，在「所有应用」找到小账本，按需设为「不允许」，表示不允许系统优化该应用。 | [华为后台运行排查](https://consumer.huawei.com/cn/support/content/zh-cn00428704/) · [华为启动管理说明](https://consumer.huawei.com/cn/support/content/zh-cn00458250/) |
| 荣耀，MagicOS / Magic UI | 在「设置」搜索「应用启动管理」或「启动管理」，关闭小账本的「自动管理」，检查「允许后台活动」。重启后才漏记时，也检查同页的「允许自启动」「允许关联启动」。部分机型可在「电池优化」中按需设为「不允许」。 | [荣耀后台运行排查](https://www.honor.com/cn/support/content/zh-cn00406916/) · [荣耀消息提醒排查](https://www.honor.com/cn/support/content/zh-cn00685514) |
| OPPO / 一加，ColorOS | ColorOS 14 手册的入口为「设置 → 应用 → 自启动」，后台耗电在「设置 → 电池 → 更多设置 → 应用耗电管理」下。搜索「自启动」和「后台活动」后，查看小账本的相应选项。ColorOS 15 的电池页还提供「应用耗电详情」。 | [ColorOS 14 自启动手册](https://s3.ap-southeast-1.amazonaws.com/sgp-sow-cms-oppo-com/cms/userManual/manual/f888f4f6-4f81-4759-8aaa-115f25e31bb4/ColorOS_14.0_User_Manual_V1.0_20231227.pdf#page=111) · [ColorOS 14 后台耗电手册](https://s3.ap-southeast-1.amazonaws.com/sgp-sow-cms-oppo-com/cms/userManual/manual/f888f4f6-4f81-4759-8aaa-115f25e31bb4/ColorOS_14.0_User_Manual_V1.0_20231227.pdf#page=160) · [ColorOS 15 电池说明](https://www.coloros.com/instruction?id=851) |
| vivo / iQOO，OriginOS | 在「设置 → 应用与权限 → 权限管理」查找「自启动」。息屏后被清理时，打开「设置 → 电池 → 后台耗电管理」，按需为小账本选择「允许后台高耗电」或机型上同义的选项。 | [vivo 消息通知排查](https://kefu.vivo.com.cn/robot/imgmsgData/3dfcdb616d0542b4baa4e9ead6d75c5e/index_1.html) |
| 三星，One UI | 打开「设置 → 电池 → 后台使用限制」，把小账本移出「休眠应用」「深度休眠应用」。部分型号可以将它加到「从不自动休眠的应用」。「电池」也可能在「设备维护」下。 | [三星应用管理说明](https://developer.samsung.com/mobile/app-management.html) · [三星后台使用限制](https://www.samsung.com/ca/support/mobile-devices/galaxy-phone-sleeping-apps/) |

华为 HarmonyOS 5 及以上的原生鸿蒙设备需要单独验证。安卓 APK 的通知监听依赖 Android 系统服务。若通过第三方兼容环境运行，能否读取宿主系统通知取决于该环境提供的权限和接口。[华为 HarmonyOS 应用下载安装说明](https://consumer.huawei.com/cn/support/content/zh-cn16061787/)

## 系统设置接口

- `ACTION_NOTIFICATION_LISTENER_SETTINGS` 打开通知访问授权列表。`ACTION_APPLICATION_DETAILS_SETTINGS` 携带 `package:` URI 打开小账本的应用信息，用户可继续查看电池或后台选项。厂商未提供对应页面时，可回退到 `ACTION_SETTINGS`。[Android Settings API](https://developer.android.com/reference/android/provider/Settings)
- `ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS` 打开 Android 电池优化名单，无需携带包名。`PowerManager.isIgnoringBatteryOptimizations()` 只反映 Android 的电源豁免名单。默认的电池优化状态本身是正常状态。[Android 电池优化](https://developer.android.com/training/monitoring-device-state/doze-standby) · [PowerManager API](https://developer.android.com/reference/android/os/PowerManager#isIgnoringBatteryOptimizations(java.lang.String))
- Android 9 起可用 `ActivityManager.isBackgroundRestricted()` 查询系统报告的小账本后台限制。各厂商自启动、关联启动和后台活动开关需要在对应页面确认，连接状态则以通知监听服务回调为准。[ActivityManager API](https://developer.android.com/reference/android/app/ActivityManager#isBackgroundRestricted()) · [NotificationListenerService API](https://developer.android.com/reference/android/service/notification/NotificationListenerService)
