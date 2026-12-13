# 小账本 Android 更新方案

## 分发渠道

用 GitHub 仓库 `admintertar/keep_accounts_app` 的 Releases 免费托管 APK 和更新说明。该仓库已确认为公开仓库，默认分支 `main`，检查时还没有 Release。GitHub 每个 Release 最多允许 1,000 个附件，单个附件须小于 2 GiB，文档列明 Release 总大小和下载带宽无上限。首版可本机签包并手动上传。后续如果在公开仓库运行 GitHub Actions，标准托管 runner 免费，私有仓库的 Actions 按套餐额度计量。[Releases 限额](https://docs.github.com/en/repositories/releasing-projects-on-github/about-releases) · [Actions 计费](https://docs.github.com/en/billing/concepts/product-billing/github-actions)

## 用户怎么更新

1. 在「设置 → 检查更新」显示当前版本。App 当天首次进入前台时也可检查一次，发现新版时在设置页显示提示。查询失败时账本照常使用，手动检查给出明确的重试入口。
2. 有新版时显示版本、更新说明和大小。用户点「下载更新」后显示进度，并可取消。下载失败时提供重试与「打开发布页」，方便改用浏览器下载。
3. 下载完成后校验文件与版本信息，通过 Android 系统安装器展示确认。应用声明 `REQUEST_INSTALL_PACKAGES`。Android 8 及以上若还未允许小账本安装外部应用，在用户点「安装」时引导去系统授权，返回后重新检查权限。Android 12 及以上的安装会话显式要求用户确认。用户可取消安装，下次可以用已校验的文件重试。Android 7.x 单独验证系统安装提示。[Android 安装授权](https://developer.android.com/reference/android/content/pm/PackageManager#canRequestPackageInstalls()) · [安装会话确认](https://developer.android.com/reference/android/content/pm/PackageInstaller.SessionParams#setRequireUserAction(int))
4. 实际设备上浏览器与 App 都无法访问 GitHub 时，通过可信渠道把同一份已签名的 APK 传到手机，再从文件管理器安装。国内可用性需要在目标手机上分别测试版本查询和附件下载。

## 发布附件与客户端校验

- 每个稳定 Release 包含通用包 `keep-accounts.apk` 和 `update.json`。发布脚本从最终签名的 APK 读取包名、`versionName`、`versionCode`，并生成字节数和 SHA-256。`update.json` 记录 `schemaVersion`、`packageName`、`versionName`、`versionCode`、`apkName`、`sizeBytes`、`sha256`。Release 正文给用户看更新说明。
- App 优先查询经实测可访问的国内加速地址 `gh-proxy.com` 与 `gh-proxy.org`，最后才连接 GitHub 直链。附件下载按同样顺序逐个回退。代理可能变更、限速或停止服务，超时后自动试下一个，全部失败时允许用户重试。更新发现后先显示版本、大小和 Release 正文，用户点击后才下载。客户端下载阶段使用 `GET /repos/admintertar/keep_accounts_app/releases/latest`，再读取其中的 `browser_download_url`。公开查询无需账号令牌，匿名 REST 主限额是同一出口 IP 每小时 60 次。前台自动检查按天缓存，接口限流时按 GitHub 响应退避。[最新 Release API](https://docs.github.com/en/rest/releases/releases#get-the-latest-release) · [REST API 限流](https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api)
- Flutter 负责设置入口、版本说明和进度。Kotlin 读取本机版本、在应用私有目录管理下载，并通过 Android 系统安装程序交接。只有用户允许安装外部应用后才打开安装确认页。安装前核对文件大小、SHA-256、APK 包名、实际版本码和安装包证书。候选 APK 的签名证书必须匹配本机已安装版本的正式证书。下载时仅连接预期的 GitHub、两个加速站以及附件 CDN，分段写入临时文件，校验完成才转为可安装状态。系统安装器最终验证 APK 签名并决定是否允许覆盖。[Android 更新匹配规则](https://developer.android.com/google/play/app-updates)

## 现有版本怎么迁移

项目当前包名是 `com.waitylyou.keep_accounts_app`，应用版本为 `1.0.3`。Release 构建沿用当前项目 debug keystore 的自签名证书。该证书与此前已生成的 Release APK 相同，因此可用于当前安装群的兼容升级。通用 APK 的版本码设置为 `2005`，高于测试设备上曾安装的 `2004`。Flutter 按 ABI 分包时会给版本码前缀，发布更新清单应使用 ARM64 通用构建，不要直接使用带 ABI 前缀的分包版本码。

自签名发布使用该稳定 keystore 对所有 Release 包签名。签名文件与密码保存在受控设备并备份，禁止放入 GitHub 仓库或 APK 附件。应用安装后每次更新必须继续使用相同密钥，包名相同且 `versionCode` 递增。密钥丢失后旧安装无法直接覆盖升级。Android 覆盖更新要求包名和签名证书匹配。[Android 更新匹配规则](https://developer.android.com/google/play/app-updates) · [应用签名](https://developer.android.com/studio/publish/app-signing)

已经用旧 debug 包记过账的设备，先用**与设备原证书一致、版本码更高**的过渡包覆盖旧版，补上本地备份与恢复。通过 Android 文件选择器把备份写到用户选定的本地目录，例如「下载」，并回读校验文件，确保卸载后仍可访问。备份应覆盖手动及自动流水、自定义分类、商户映射、待确认队列及去重状态。先在测试设备验证恢复，再迁移实际账本。用户确认备份成功后，卸载 debug 版、安装正式签名版并恢复备份，随后检查系统通知读取授权。若找不到设备旧版对应的签名密钥，先保留旧版及数据。新设备可以直接安装正式签名版。当前项目的导入导出入口仍是占位，过渡备份属于迁移前置工作。[现有数据与导入导出状态](ui-design.md) · [Android 文件选择器](https://developer.android.com/training/data-storage/shared/documents-files)

## 当前实现与发布准备

- Android 设置页已加入版本检查入口。客户端依次查询两个国内加速站，然后回退 GitHub 直链，解析最新稳定 Release 的 `update.json` 和 APK 附件。
- 开始下载前向用户显示 Release 正文与文件大小。下载完成后校验预期长度、SHA-256、包名、安装包版本码高于本机版本码、APK 签名证书与已安装应用一致。之后调用 Android 系统安装程序，由用户确认安装。
- `gh-proxy.com`、`gh-proxy.org` 是第三方服务，当前仅对网络连通性做了请求测试。它们的服务持续性、手机网络覆盖、附件重定向方式及大文件下载仍需真机验证。代理只负责传输，哈希和系统签名验证失败时拒绝安装。
- GitHub 仓库初始为空，仍需发布首个 APK Release。上传附件必须包含 `update.json` 及名称与清单完全相同的 APK。自签名 keystore 必须通过项目配置提供，当前机器环境中的 debug keystore 不应作为长期生产秘密直接上传或放进项目。

## 实施与验收

| 阶段 | 交付 | 验收 |
| --- | --- | --- |
| 1. 完成发布配置 | 稳定自签名 keystore、签名配置、更新清单生成脚本与首个 Release | keystore 保存在安全位置并完成备份。用 `apksigner verify --print-certs` 核对旧版与新包证书，发布后核对 APK SHA-256 和清单。 |
| 2. 补齐更新体验 | 显示更新说明、下载进度、取消与打开 Release 页面 | 用相同版本、较低版本、较高版本、断网和限流响应验证提示与重试。 |
| 3. 验证真实更新 | 首次稳定包、后续升级包、现有数据迁移步骤 | 用两份同签名、不同版本码的 APK 验证覆盖升级。核对原流水、分类、映射、待确认记录和通知读取状态。验证下载中断、错误哈希、错误签名和取消安装时原账本仍可用。用模拟器和目标国内 ROM 各走一遍。 |

首次安装包含更新入口的版本需要用户手动安装一次。若正式版本发布有缺陷，通过更高 `versionCode` 发布修复包。
