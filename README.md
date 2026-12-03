# 屏憩

菜单栏休息提醒。到点看远处，站起来走一走。

需要 macOS 14 或更高版本。没有 Dock 图标，状态在菜单栏。

## 安装

从 [Releases](https://github.com/xujingbao/pingqi/releases) 下载 `PingQi-1.0.0-macOS.zip`，解压后把 `PingQi.app` 放进「应用程序」。

当前安装包是 Apple Silicon。第一次打开若被系统拦住，在访达里按住 Control 点 `PingQi.app`，再选「打开」。

## 使用

- 眼睛休息默认 20 分钟一次，放松 20 秒。站立活动默认 45 分钟一次，活动 2 分钟。
- 休息时每块屏幕各有一张全屏卡片。
- `⌘L` 或菜单里的「现在开始」会立刻进入休息，到点不会自己关掉。定时弹出的休息到点会自己结束。
- 拖延惩罚默认开着：休息没过半不能结束，稍后最多两次。每躲一次，下次更早响起，休息更长。做满一次就清零。
- 可以暂停、免打扰，以及登录时启动。

## 背景

- **山水插画**在应用里。
- **地平线**用的是这台 Mac 自带的静态壁纸。
- **自然景观**的列表和缩略图来自系统壁纸目录。4K 原片不在安装包里，选中后在后台缓存到 `~/Library/Application Support/PingQi/Aerials/`。没下完就先在线播放，下完后用本地文件。一次只缓存一支。

这些系统壁纸和自然景观原片属于 Apple，不会放进这个仓库。

## 构建

```bash
xcodebuild -project PingQi.xcodeproj -scheme PingQi -configuration Debug build
```

工程由 `project.yml` 生成。改过文件列表后，用 [XcodeGen](https://github.com/yonaskolb/XcodeGen) 执行 `xcodegen generate`。

推送 `v*` 标签时，GitHub Actions 会打 Release 包并发布。

© 2026 UEC Studio
