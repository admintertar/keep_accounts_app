---
name: keep-accounts-release
description: 为小账本准备 Android 签名 APK 和更新清单，或在 GitHub Releases 发布新版本。适用于升级版本号、打 release 分支和标签、验证签名兼容性及检查应用内更新源。
---

# 小账本 Android 发布

从仓库根目录执行。`origin` 对应 `admintertar/keep_accounts_app`，Android 包名是 `com.waitylyou.keep_accounts_app`。按任务要求执行本地打包或完整发布。完整发布包括推送 Git 引用和公开 GitHub Release。

## 确定版本和发布提交

1. 检查 `git status --short --branch`、本地和远程分支、标签及 GitHub 最新稳定 Release。用 `git branch --no-merged main` 找出尚未合入的分支，先读差异，再按本次发布范围处理。保留工作区中与发布无关的改动。
2. 在 `pubspec.yaml` 更新 `version: X.Y.Z+N`。`X.Y.Z` 对应应用版本和标签 `vX.Y.Z`。`N` 必须高于上一版公开 APK 实际使用的 `versionCode`，也要高于本次承诺覆盖的旧包版本码。以已发布的 `update.json` 或 `aapt dump badging` 的读数为准。`1.0.3` 的 ARM64 APK 使用版本码 `2005`。Flutter 的 `--split-per-abi` 会给每种 ABI 加版本码偏移，本项目发布不使用该选项。
3. 需要创建发布分支时使用 `release/X.Y.Z`。在最终发布提交上构建，记录提交 SHA。需要合入 `main` 时先确认该分支可快进。让发布分支、标签和 APK 对应同一个提交。

## 配置签名并准备附件

从受控备份取用已经发布过的自签名密钥。Gradle 读取被 Git 忽略的 `android/key.properties`，字段为 `storeFile`、`storePassword`、`keyAlias` 和 `keyPassword`。`storeFile` 可用绝对路径。相对路径从 `android/app/` 解析，例如 `../keystore/keep-accounts-release.jks`。签名材料只通过本地受限权限文件或密钥管理器提供，避免在日志和版本库中暴露实际值。

当前发布证书沿用 `1.0.3` 自签名证书，公开 SHA-256 指纹为 `8de5c23dec851a70ea36b70731d0c4bf57f299097236f67f112a7aab235ca2b9`。Gradle 在缺少 `key.properties` 时会自动使用本机 debug 签名。发布前检查配置存在，再用 `apksigner` 核对构建结果与已发布证书。找不到原密钥或证书指纹不一致时，暂停分发并找回原密钥。

将 `build_tools` 指向本机 Android SDK 对应的 `build-tools/<版本>` 目录。发布只构建 `arm64-v8a` 的单个 APK，使用 `--target-platform android-arm64` 保留 `pubspec.yaml` 的版本码。把实际文件复制为 `keep-accounts.apk`，再从待上传的这一份生成清单。

```bash
flutter analyze && flutter test && flutter build apk --release --target-platform android-arm64
out=build/app/outputs/flutter-apk
cp "$out/app-release.apk" "$out/keep-accounts.apk"
"$build_tools/aapt" dump badging "$out/keep-accounts.apk" | grep '^native-code:'
"$build_tools/apksigner" verify --print-certs "$out/keep-accounts.apk"
python3 scripts/create_update_manifest.py "$out/keep-accounts.apk" \
  --aapt "$build_tools/aapt" --output "$out/update.json"
```

确认 `native-code` 只列出 `arm64-v8a`，签名验证通过，证书匹配，且 `update.json` 中的包名、版本名、版本码、文件名、字节数和 SHA-256 与本次产物一致。有可用的 ARM64 模拟器或设备时，用同签名旧包试一次覆盖升级，确认已记账流水仍在。已安装的设备需要支持 `arm64-v8a` 才能使用该更新包。

## 发布和核对更新源

1. 推送发布分支和需要更新的 `main`，创建并推送指向构建提交的附注标签。检查目标标签是否已发布。已公开版本需要修复时，使用新标签和更高版本码，保留原 APK、清单及标签供已安装设备和代理缓存使用。
2. 依据版本差异写中文更新说明，把 APK 和清单一起上传到同一个草稿。`gh` 用磁盘文件的实际名称作为附件名，`文件名#文本` 只会设置显示标签。将 `$tag`、`$version` 和 `$release_notes` 分别设为版本标签、版本名及更新说明文件路径。

   ```bash
   gh release create "$tag" "$out/keep-accounts.apk" "$out/update.json" \
     --repo admintertar/keep_accounts_app --verify-tag --draft \
     --title "小账本 $version" --notes-file "$release_notes"
   gh release view "$tag" --repo admintertar/keep_accounts_app --json assets,url
   ```

3. 确认两个附件都已上传且文件名精确匹配。通过 `gh release download` 从草稿下载到临时目录，核对清单与 APK 的大小和哈希，再执行 `gh release edit "$tag" --repo admintertar/keep_accounts_app --draft=false --latest`。上传中途失败时先查看草稿附件状态，补齐或替换草稿里不匹配的附件后重新核对。
4. 公开后查看 `https://api.github.com/repos/admintertar/keep_accounts_app/releases/latest`，并按 App 的顺序检查 `https://gh-proxy.com/`、`https://gh-proxy.org/` 加原始 API 或附件 URL，以及 GitHub 直链。核对最新标签、两个附件的 `browser_download_url` 和 APK 的实际 SHA-256。代理缓存尚未同步时先确认 GitHub 上的数据，再复查代理。报告实测的下载源、发布链接、版本码、提交 SHA、签名验证和设备升级结果。
