---
name: pingqi
description: >-
  维护屏憩（PingQi）macOS 菜单栏休息应用：⌘L 热键、菜单栏无 Dock、版本与站点安装包。
  在改 PingQi、屏憩、RestHotKey、⌘L、休息提醒、打包或发版时使用。
---

# 屏憩

菜单栏休息提醒。设置里可切中文或 English，没选过就跟系统（首选语言以 zh 开头用中文）。署名 © 2026 UEC Studio。

## 应用形态

- `LSUIElement`，`setActivationPolicy(.accessory)` 在 `willFinishLaunching` 和 `didFinishLaunching` 都要设。没有 Dock 图标。
- 关于在设置的「关于」页。意义跟网页，按句断开，文字居中。一句超过画面宽度七成时，在逗号或冒号处再拆开，再匀速慢慢上移。不要停住再跳。进入关于页时，第一行从滚动区中间开始。文字可以用鼠标上下拖，拖动时停住，松开后从停下的地方继续滚。
- 语言记在 `pingqi.language`：没这个键是跟随系统，`zh` / `en` 是手动选择。提醒页最上面。窗口 identifier 是 `pingqi-settings`。休息文案按当前语言从同一序号取出。
- 皮肤记在 `pingqi.skin`。没这个键是墨。还可以选青暖、紫、青、暖、苔。菜单里两项提醒的颜色跟着变。休息画面仍用壁纸。
- 主题记在 `pingqi.theme`。没这个键是跟随系统，还可以选亮色或暗色。菜单和设置跟着变。休息画面不改。
- 眼睛和站立同时出现时，休息画面只放一个倒计时，取还剩更久的那一项。两边仍各自保留提示和按钮。
- 工程由 `project.yml` 生成。新增或移动源文件后执行 `xcodegen generate`，否则不会进编译目标。

## ⌘L

全局快捷键是 Carbon，不是 SwiftUI。

- `InstallEventHandler` 和 `RegisterEventHotKey` 都挂 `GetEventDispatcherTarget()`。
- 不要改回 `GetApplicationEventTarget()`。菜单栏应用没被点开之前，应用目标收不到按键。
- 签名 `0x706E7169`，键是 `kVK_ANSI_L` + `cmdKey`。检查 `OSStatus`，失败最多重试 8 次，间隔 0.4 秒。
- SwiftUI 菜单栏场景会丢掉第一次注册。`didFinish` 里 `install()` 之后，在下一个 runloop 再 `reinstall()`。
- 不要用辅助功能去按「现在开始」做验证。拖延惩罚下，休息没过半不能结束。不要为了截图启动一次休息。

## 发版

本机不构建，也不打 zip。构建只在远端：`.github/workflows/release.yml`，推送 tag `v*` 后由 runner `xcode-27` 跑。不要在这台 Mac 上执行 `xcodebuild` 来发版。

- 版本在 `project.yml` 的 `MARKETING_VERSION` 和 `CURRENT_PROJECT_VERSION`。改过源文件后仍要本地 `xcodegen generate`，让新文件进工程。当前是 1.0.5，构建号 6。
- 用户下载的是站点上的 zip：`https://uecstudio.com/pingqi/PingQi-<版本>-macOS.zip`。网页和 `version.json` 都只用这个地址。不要把下载链到 GitHub Releases，也不要把 Release 附件当作安装包。
- 远端打好包后，把 zip 放到服务器 `/opt/1panel/www/sites/uecstudio/index/pingqi/`。直接 scp 进站点目录会被拒绝：先传到 `601127-work:/tmp/`，再 `sudo -n cp` 进去并 `chmod 644`。旧 zip 留在服务器上。
- 检查更新读 `https://uecstudio.com/pingqi/version.json`，字段是 `version` 和 `url`。`url` 必须是上面的本站 zip。关于页可手动检查。启动时静默查一次，失败不提示。有新版本时菜单给出下载。
- 已推送的 `v1.0.0` 不要改。新版本用新 tag。用户没说发布时，不要推 tag。
- 工作流里的 Release 用 ad-hoc 签名 `CODE_SIGN_IDENTITY="-"`。zip 前删掉 `._*`，`dot_clean -m`，再用 `COPYFILE_DISABLE=1 ditto -c -k --norsrc --keepParent`。
- 若产物里没有 `AppIcon.icns` 或 `Assets.car`，在远端用 `xcrun actool` 补上。`xcodebuild` 曾经漏过这两项。
- 工作流的发布步骤用 `scp` 把 zip 传到 `601127-work:/tmp/`，再 `sudo -n cp` 进站点目录。runner 上要能以 `601127-work` 连到这台服务器。不要 `gh release create`。

## Windows

- 代码在 `windows/PingQi`，.NET 10 WPF，托盘用 WinForms `NotifyIcon`。逻辑按 `AppModel.swift` 逐项移植，改 macOS 的计时或文案时两边一起改。
- 热键 `Ctrl+Alt+L`（`Win+L` 是系统锁屏，`Ctrl+L` 和浏览器冲突）。`RegisterHotKey` 挂在只收消息的窗口上，失败重试 8 次，间隔 0.4 秒。
- 面板和设置窗口用 Fluent `ThemeMode`。休息卡片自绘，不套主题。窗口按物理像素用 `SetWindowPos` 铺满每块屏幕。
- 状态在 `%APPDATA%\PingQi\settings.json`。锁屏用 `SystemEvents.SessionSwitch`。
- 发版：`.github/workflows/release-windows.yml`，推 `v*` 时与 macOS 一起出包。只发 Windows 时推 `win-v<版本>`。`windows-latest` 构建后把 `PingQi-<版本>-Windows.zip` 挂到同名 GitHub Release，只作中转。版本号来自标签。
- 仓库已公开。`xcode-27` 是 GitHub 托管 runner，上面没有 `601127-work`，工作流里 scp 一定失败。包由服务器自己拉：`ssh 601127-work 'cd /tmp && curl -fsSL --noproxy "*" -o uec-pingqi-win.zip https://github.com/xujingbao/pingqi/releases/download/<tag>/PingQi-<版本>-Windows.zip'`，再 `sudo -n cp` 进站点目录、`chmod 644`。拉完用 `sha256sum` 与 Release 资产的 digest 比对。
- 查 Actions：`curl https://api.github.com/repos/xujingbao/pingqi/actions/runs`，不用登录 `gh`。
- `version.json` 里 Windows 读 `windows.version` 和 `windows.url`，macOS 不读这一段。
- 本机编译检查：`~/.dotnet/dotnet build windows/PingQi -p:SelfContained=false -p:RuntimeIdentifier= -p:PublishSingleFile=false --source https://mirrors.cloud.tencent.com/nuget/`。nuget.org 在这台机器上常断。不要在本机 publish 打包。

## 不要放进仓库

系统壁纸和自然景观原片属于 Apple。山水在应用资源里。自然景观缓存到 `~/Library/Application Support/PingQi/Aerials/`，一次只缓存一支。
