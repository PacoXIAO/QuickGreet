# QuickGreet / 轻问候 （人脉管理 关系维护 日常问候）

[![Swift](https://img.shields.io/badge/Swift-5.9+-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://www.swift.org/)
[![macOS](https://img.shields.io/badge/macOS-12%E2%80%9314-111111?style=for-the-badge&logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![SwiftPM](https://img.shields.io/badge/SwiftPM-supported-2E8B57?style=for-the-badge)](https://www.swift.org/package-manager/)
[![License](https://img.shields.io/github/license/PacoXIAO/QuickGreet?style=for-the-badge&label=License)](LICENSE)
[![Stars](https://img.shields.io/github/stars/PacoXIAO/QuickGreet?style=for-the-badge&logo=github)](https://github.com/PacoXIAO/QuickGreet/stargazers)

QuickGreet is a local-first macOS menu bar app for lightweight relationship maintenance. It helps you keep a small contact list, rotate contact cards, copy short greetings, and optionally generate greetings from user-provided model settings.

QuickGreet 是一款本地优先的 macOS 菜单栏应用，用于轻量维护关系：管理联系人、随机推荐联系卡片、复制简短问候语，并可在用户自行配置模型服务后生成问候语。

## Download / 下载

Download the latest macOS DMG from [GitHub Releases](https://github.com/PacoXIAO/QuickGreet/releases/latest).

请从 [GitHub Releases](https://github.com/PacoXIAO/QuickGreet/releases/latest) 下载最新 macOS DMG。

Current packaged build / 当前打包版本：`1.0 (5)`

SHA256:

```text
3ea728621e50f9002eab30e8655ebd5e6a1c4b31889301f793661371aacebf23
```

## Features / 功能

- Local contacts and outreach logs / 本地联系人与触达记录
- Four built-in news sources / 内置 4 个新闻源
- Local template greetings without a server / 无需服务器的本地模板问候
- Optional model generation with API keys stored in a local `.env` file / 多个大模型生成，API Key 存入本机 `.env` 文件

## Privacy / 隐私

Contacts, notes, model settings, and interaction logs are stored locally. Contact notes are not sent to model providers. API keys are stored in a local `.env` file rather than Keychain.

联系人、备注、模型设置和触达记录都保存在本机。联系人备注不会发送给模型服务商。API Key 存在本机 `.env` 文件，不再写入 macOS Keychain。

## Build / 构建

Open-source builds compile as Free-only builds. 

开源构建默认只能编译出 Free 版本。

```sh
swift test
swift build
./scripts/build-release-dmg.sh
```

## Star History / 星标历史

[![Star History Chart](https://api.star-history.com/svg?repos=PacoXIAO/QuickGreet&type=Date)](https://www.star-history.com/#PacoXIAO/QuickGreet&Date)
