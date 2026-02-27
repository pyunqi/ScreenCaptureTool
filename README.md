# ScreenCaptureTool

macOS 菜单栏截图工具。一键截图，自动将文件路径复制到剪贴板，专为配合 Claude Code 等 AI 工具使用而设计。

## 功能

- **全局快捷键** `Cmd+Ctrl+S` 触发截图
- **交互式区域选择**（调用系统 screencapture）
- **自动复制路径**到剪贴板，粘贴即可在 Claude Code 中使用
- **按日期分目录**存储：`~/Screenshots/2026-02-27/screenshot_08-30-00.png`
- **截图清理**：支持清理 7/30/90 天前的截图，删除前有确认提示
- **菜单栏常驻**，不占用 Dock 位置

## 安装

### 从源码构建

```bash
git clone <repo-url>
cd ScreenCaptureTool
bash scripts/build.sh
```

构建产物在项目根目录：`ScreenCaptureTool.app`

### 直接使用

从 Releases 下载 `ScreenCaptureTool.zip`，解压后将 `.app` 拖到任意位置。

## 使用

### 启动

```bash
open ScreenCaptureTool.app
```

首次启动需要授权以下权限（macOS 会弹窗提示）：

- **屏幕录制** — 用于截图
- **辅助功能**（可选）— 如遇热键不生效，添加此权限

授权路径：**系统设置 → 隐私与安全性**

> 未签名的 app 首次打开会提示"无法验证开发者"，右键点击 app → 打开，或在系统设置 → 隐私与安全性中点击"仍要打开"。

### 截图

1. 按 **`Cmd+Ctrl+S`**（或点击菜单栏相机图标 → "截图"）
2. 屏幕上出现十字光标，框选截图区域
3. 截图自动保存到 `~/Screenshots/日期/` 目录
4. 文件绝对路径自动复制到剪贴板
5. 在 Claude Code 中直接粘贴路径即可

### 清理

菜单栏相机图标 → **清理截图...** → 选择清理 7/30/90 天前的截图。

删除前会显示将删除的目录数、文件数和占用空间，确认后才执行。

### 开机自启

**系统设置 → 通用 → 登录项** → 点击 "+" → 选择 `ScreenCaptureTool.app`

## 截图目录结构

```
~/Screenshots/
├── 2026-02-27/
│   ├── screenshot_08-30-00.png
│   ├── screenshot_14-15-30.png
│   └── ...
├── 2026-02-28/
│   └── ...
└── screencapturetool.log
```

## 技术细节

- **语言**: Swift (纯 AppKit，无第三方依赖)
- **构建**: Swift Package Manager
- **最低系统**: macOS 13 (Ventura)
- **热键**: Carbon `RegisterEventHotKey` API（无需辅助功能权限）
- **截图**: 系统 `/usr/sbin/screencapture -i`
- **菜单栏**: `LSUIElement=true`，不显示 Dock 图标

## 项目结构

```
├── Package.swift                        # SPM 配置
├── Info.plist                           # LSUIElement=true
├── Sources/ScreenCaptureTool/
│   ├── main.swift                       # 应用入口
│   ├── AppDelegate.swift                # 菜单栏、热键注册
│   ├── ScreenshotManager.swift          # 截图、剪贴板、清理
│   └── Logger.swift                     # 文件日志
└── scripts/build.sh                     # 构建并打包 .app
```

## License

MIT
