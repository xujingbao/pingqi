---
name: pingqi
description: >-
  维护屏憩（PingQi）macOS 菜单栏休息应用：⌘L 热键、菜单栏无 Dock、版本与站点安装包。
  在改 PingQi、屏憩、RestHotKey、⌘L、休息提醒、打包或发版时使用。
---

# 屏憩

菜单栏休息提醒。中文界面。署名 © 2026 UEC Studio。

## 应用形态

- `LSUIElement`，`setActivationPolicy(.accessory)` 在 `willFinishLaunching` 和 `didFinishLaunching` 都要设。没有 Dock 图标。
- 工程由 `project.yml` 生成。新增或移动源文件后执行 `xcodegen generate`，否则不会进编译目标。

## ⌘L

全局快捷键是 Carbon，不是 SwiftUI。

- `InstallEventHandler` 和 `RegisterEventHotKey` 都挂 `GetEventDispatcherTarget()`。
- 不要改回 `GetApplicationEventTarget()`。菜单栏应用没被点开之前，应用目标收不到按键。
- 签名 `0x706E7169`，键是 `kVK_ANSI_L` + `cmdKey`。检查 `OSStatus`，失败最多重试 8 次，间隔 0.4 秒。
- SwiftUI 菜单栏场景会丢掉第一次注册。`didFinish` 里 `install()` 之后，在下一个 runloop 再 `reinstall()`。
- 不要用辅助功能去按「现在开始」做验证。拖延惩罚下，休息没过半不能结束。不要为了截图启动一次休息。

## 发版

- 版本在 `project.yml` 的 `MARKETING_VERSION` 和 `CURRENT_PROJECT_VERSION`，改完执行 `xcodegen generate`。当前是 1.0.1，构建号 2。
- 用户下载的是站点上的 zip：`https://uecstudio.com/pingqi/PingQi-<版本>-macOS.zip`。不要把下载链到 GitHub Releases。
- 已推送的 `v1.0.0` 不要改。新版本用新 tag。
- 用户没说打包或发布时，不要打包。
- Release 用 ad-hoc 签名 `CODE_SIGN_IDENTITY="-"`。zip 前删掉 `._*`，`dot_clean -m`，再用 `COPYFILE_DISABLE=1 ditto -c -k --norsrc --keepParent`。
- 若产物里没有 `AppIcon.icns` 或 `Assets.car`，用 `xcrun actool` 补上。`xcodebuild` 曾经漏过这两项。

## 不要放进仓库

系统壁纸和自然景观原片属于 Apple。山水在应用资源里。自然景观缓存到 `~/Library/Application Support/PingQi/Aerials/`，一次只缓存一支。
