# QuickGreet / 轻问候

QuickGreet is a local-first macOS menu bar app for lightweight relationship maintenance. It helps you keep a small contact list, rotate contact cards, copy short greetings, and optionally generate greetings from user-provided model settings.

QuickGreet 是一款本地优先的 macOS 菜单栏应用，用于轻量维护关系：管理联系人、随机推荐联系卡片、复制简短问候语，并可在用户自行配置模型服务后生成问候语。

## Features / 功能

- Local contacts and outreach logs / 本地联系人与触达记录
- Four built-in news sources / 内置 4 个新闻源
- Local template greetings without a server / 无需服务器的本地模板问候
- Optional model generation with API keys stored in macOS Keychain / 可选大模型生成，API Key 存入 macOS Keychain
- Free and Pro licensing boundary / Free 与 Pro 授权边界

## Privacy / 隐私

Contacts, notes, model settings, and interaction logs are stored locally. Contact notes are not sent to model providers. API keys are stored in Keychain rather than in the app bundle or source repository.

联系人、备注、模型设置和触达记录都保存在本机。联系人备注不会发送给模型服务商。API Key 存在 macOS Keychain，不会写入应用包或源码仓库。

## Build / 构建

Open-source builds compile as Free-only builds. The private Pro license validator is intentionally excluded from GitHub.

开源构建默认只能编译出 Free 版本。私有 Pro 许可证验证器会被刻意排除在 GitHub 仓库之外。

```sh
swift test
swift build
./scripts/build-release-dmg.sh
```

Owner-only Pro-capable release build:

仅项目所有者使用的可升级 Pro 发布构建：

```sh
QUICKGREET_PRO_LICENSE=1 ./scripts/build-release-dmg.sh
```

The Pro build requires local ignored files under `Sources/QuickGreetCore/PrivateLicense/`. Without those files, the public source still builds, but license keys cannot unlock Pro.

Pro 构建需要本地被忽略的 `Sources/QuickGreetCore/PrivateLicense/` 文件。没有这些文件时，公开源码仍可构建，但许可证密钥无法解锁 Pro。

## Signing / 签名

The DMG script defaults to local ad-hoc signing so it can produce a testable artifact without exposing Apple Developer credentials. For a public website release, build with your Developer ID certificate and notarize the app/DMG before publishing.

DMG 脚本默认使用本地 ad-hoc 签名，方便在不暴露 Apple Developer 凭证的情况下生成可测试文件。正式挂到网站前，请使用 Developer ID 证书签名并完成 notarization。

```sh
CODE_SIGNING_ALLOWED=YES QUICKGREET_ISOLATED_HOME=0 QUICKGREET_PRO_LICENSE=1 ./scripts/build-release-dmg.sh
xcrun notarytool submit dist/QuickGreet-*.dmg --keychain-profile YOUR_PROFILE --wait
xcrun stapler staple dist/QuickGreet-*.dmg
```

## GitHub Sync / 同步到 GitHub

```sh
git remote add origin git@github.com:YOUR_NAME/QuickGreet.git
git status
git add .
git commit -m "Prepare QuickGreet release"
git push -u origin main
```

Before pushing, confirm that `dist/`, `Private/`, `Sources/QuickGreetCore/PrivateLicense/`, `.build/`, and Xcode `xcuserdata/` files are not committed.

推送前，请确认 `dist/`、`Private/`、`Sources/QuickGreetCore/PrivateLicense/`、`.build/` 以及 Xcode 的 `xcuserdata/` 文件没有被提交。

## GitHub Release / 发布 DMG

```sh
git tag v1.0.0
git push origin v1.0.0
gh release create v1.0.0 dist/QuickGreet-*.dmg --title "QuickGreet v1.0.0" --notes "QuickGreet macOS release"
```

You can also upload the DMG from GitHub: Repository → Releases → Draft a new release → choose or create a tag → attach the DMG under binaries → Publish release.

也可以在 GitHub 网页上传 DMG：进入仓库 → Releases → Draft a new release → 选择或创建 tag → 在附件区域上传 DMG → Publish release。
