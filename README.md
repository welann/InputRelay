<div align="center">

<img src="docs/icon.png" width="112" alt="InputRelay 彩色狐狸图标">

# InputRelay

**用游戏手柄控制你的 Mac。**

移动鼠标、滚动页面、触发快捷键，为不同应用设置自己的按键布局。

![macOS](https://img.shields.io/badge/macOS-14.0%2B-blue)
![Swift](https://img.shields.io/badge/Swift-6.0-orange)
[![License](https://img.shields.io/badge/License-MIT-green)](LICENSE)

[快速开始](#快速开始) · [使用说明](#使用说明) · [常见问题](#常见问题) · [反馈问题](https://github.com/welann/InputRelay/issues)

</div>

## 功能

- **摇杆控制鼠标与滚动**：左右摇杆可分别设置为鼠标移动、滚轮或禁用，支持灵敏度、死区和加速曲线调整，以及多显示器鼠标移动。
- **按键映射**：将手柄按键绑定到键盘按键、组合键、鼠标操作或自定义 Shell 脚本。
- **直接按键录入**：按下手柄按键即可选中，再录入键盘快捷键；也可手动选择。编辑期间暂停手柄控制，重复绑定时可确认替换。
- **按应用切换配置**：通过应用名称或 Bundle ID 匹配前台应用，也可以从菜单栏锁定当前配置。
- **复制与模板**：复制现有按键和摇杆设置，或从浏览器、视频播放器模板开始。
- **按住左键拖拽**：按住手柄按键，用摇杆框选文字、拖动窗口或移动文件，松开即放下。
- **实时手柄状态**：查看连接情况、按键、扳机和摇杆反馈，按 Xbox 布局统一显示。
- **原生 macOS 应用**：SwiftUI 浅色界面，提供菜单栏快捷入口，可随时切换配置或暂停映射，无第三方依赖。

## 应用截图

### 配置管理

为不同应用管理配置，设置匹配规则并调整摇杆行为。

![InputRelay 配置管理界面：左侧为配置列表，右侧为应用匹配规则和摇杆设置](docs/app.png)

### 按键映射

直接按下要绑定的手柄按键，再选择键盘快捷键、鼠标操作或自定义脚本。

<p align="center">
  <img src="docs/keymap.png" width="640" alt="InputRelay 新建映射窗口：识别手柄按键并录入键盘按键或组合键">
</p>

## 快速开始

### 系统要求

- macOS 14.0 或更高版本。
- macOS GameController 框架可识别的扩展游戏手柄。
- 辅助功能权限，用于模拟键盘和鼠标输入。
- 从源码构建需要支持 Swift 6.0 的 Xcode Command Line Tools 或 Xcode。

### 下载发行版

前往 [Releases](https://github.com/welann/InputRelay/releases)，下载 `InputRelay-vX.Y.Z-arm64.zip`，适用于 **Apple Silicon（M 系列）Mac**。目前仅提供 arm64 预编译版本。

希望使用最新改动，可[直接下载持续构建版](https://github.com/welann/InputRelay/releases/download/continuous/InputRelay-continuous-arm64.zip)。该预发布版本会在每次推送 `main` 且测试、构建成功后自动更新，详情见[持续构建 Release](https://github.com/welann/InputRelay/releases/tag/continuous)。

解压后将 `InputRelay.app` 拖入“应用程序”。当前发行版使用临时签名，尚未经过 Apple 公证；若首次打开被 macOS 阻止，可在“系统设置 → 隐私与安全性”中查看并允许打开。

### 从源码构建

```bash
git clone https://github.com/welann/InputRelay.git
cd InputRelay
./build.sh release
open .build/InputRelay.app
```

构建产物位于 `.build/InputRelay.app`，可复制到“应用程序”文件夹后使用。构建脚本默认使用本地临时签名，也可通过 `CODE_SIGN_IDENTITY` 指定签名身份。

若要从 Raycast 搜索并启动，执行 `./install.sh release`，将应用构建并安装到 `~/Applications/InputRelay.app`，同时注册到 macOS。更新前先从菜单栏退出旧版本，安装后重新打开。

若遇到 SDK 或 SwiftUI 宏插件相关构建错误，请参阅[开发文档](docs/DEVELOPMENT.md)。版本发布信息见 [Releases](https://github.com/welann/InputRelay/releases)。

### 首次使用

1. 打开 InputRelay，在“系统设置 → 隐私与安全性”中允许当前应用。macOS 27.3 及以上可在“系统与 App 保护覆盖”中只选要控制的 App，旧版本请查看“辅助功能”。
2. 通过蓝牙或 USB 连接手柄；多模式手柄请选择 **Xbox / XInput 模式**。
3. 在“手柄状态”中确认按键、扳机和摇杆能够被识别。
4. 打开“配置管理”，选择已有配置或点击“新建配置”，设置按键映射和摇杆行为。
5. 需要针对某个应用切换配置时，在该配置中添加应用匹配规则。

权限状态会自动刷新。应用不显示 Dock 图标；关闭主窗口后仍在运行，可通过菜单栏的“打开设置”或在 Raycast 中再次启动 InputRelay 来重新打开窗口。

## 使用说明

### 创建按键映射

1. 选择要编辑的配置，点击“添加映射”。
2. 按下要绑定的手柄按键，或使用“手动选择”。
3. 选择映射动作。对于键盘快捷键，点击“录入键盘按键”，按下目标按键或组合键，全部松开后完成录入。
4. 点击“保存”。如果该手柄按键已有绑定，可以确认替换或重新选键。

摇杆方向在“摇杆设置”中配置。系统保留的组合键可能无法录入。

### 默认配置

首次运行会创建“全局配置”和“浏览器专用”。下面是默认按键映射，可按习惯修改：

| 手柄按键 | 全局配置 | 浏览器专用 |
| --- | --- | --- |
| A | Return | Return |
| B | Esc | ⌘W，关闭标签页 |
| X | — | ⌘T，新建标签页 |
| Y | — | ⌘R，刷新 |
| LB / RB | ⌘[ / ⌘] | ⌘[ / ⌘]，后退 / 前进 |
| LT / RT | 鼠标左键 / 右键 | 鼠标左键 / 右键 |
| 方向键 | 键盘方向键 | — |

具体操作效果取决于当前应用对快捷键的支持。

### 复制、恢复与切换配置

在配置详情中点击“复制配置”，副本会保留按键和摇杆设置，应用规则留空。新建配置时也可以选择“浏览器”或“视频播放器”模板，模板会跳过已被使用的同一规则。删除全局配置后，可在新建时选择“全局配置”恢复默认按键。

自动切换时优先匹配 Bundle ID，其次是应用全名和名称包含规则，最后回到全局配置。全局配置改名后仍然有效。没有可用的全局配置且没有匹配时，手柄不会触发操作。

### 用手柄拖拽

在“添加映射”中选择一个按键，将动作设为“鼠标操作 → 按住左键拖拽”。按住该键并移动摇杆，松开结束拖拽。普通“左键单击”仍然只点击一次。跨应用拖拽前可先锁定配置，避免切换配置时提前松开。

### 摇杆与脚本

在“摇杆设置”中选择鼠标移动或滚轮模式，并调整灵敏度、死区和线性 / 加速 / 精确曲线。如果鼠标在松开摇杆后仍移动，可适当增大死区。

“自定义脚本”可执行 Shell 命令，也可通过 `osascript` 调用 AppleScript。例如：

```bash
# 截图到剪贴板
screencapture -c

# 设置系统音量
osascript -e 'set volume output volume 50'
```

### 菜单栏控制

点击菜单栏中的狐狸图标，可以查看当前配置和连接状态、切换到任意配置、暂停或恢复映射，以及打开主窗口或退出应用。勾选“锁定当前配置”可暂停自动切换，取消勾选会立即匹配前台应用。锁定仅在本次运行中生效。

## 常见问题

### Raycast 只能搜到项目文件夹？

先执行 `./install.sh release`，安装真正的 `.app`；项目文件夹本身不是应用。如果仍未显示，在 Raycast 的 Applications 设置中确认搜索范围包含 `~/Applications`，且 InputRelay 未被取消勾选。参见 [Raycast 应用搜索说明](https://manual.raycast.com/applications)。

### 支持哪些手柄？

目前仅使用**冰原狼 4** 进行过实际测试。理论上，所有能被 macOS GameController 识别为扩展游戏手柄的 Xbox 控制器都可使用，但其他型号尚未逐一验证。

应用按 Xbox 按键位置统一显示名称；冰原狼等多模式设备建议使用 Xbox / XInput 模式。仅提供原始 HID 输入的设备不保证支持，Xbox 系统键也可能被 macOS 保留。

### 选择了特定 App，如何检查是否生效？

在“高级设置”确认状态为“按 App 授权”。将目标 App 切到前台停留两秒，再切回 InputRelay 看“最近检测”。授权范围和按键配置分开管理，锁定配置不会扩大授权。键盘快捷键发送给已授权的前台进程，指针、点击和滚动仍由系统按实际目标检查。在目标窗口中测试实际操作，避免通过“手柄状态”或权限标签推断输入已送达。

### 已经授予辅助功能权限，为什么仍提示未授权？

本地临时签名的应用在重新构建或更换路径后，可能需要重新授权。在“高级设置”点击“定位当前应用”，从系统辅助功能列表移除旧条目，再添加当前 `.app`，然后重启应用。

### 会影响正常使用键盘鼠标或玩游戏吗？

InputRelay 不会禁用原有键盘和鼠标。玩游戏时建议从菜单栏暂停映射，避免手柄操作同时触发桌面快捷键。

### 关闭窗口后如何彻底退出？

关闭窗口不会退出应用。点击顶部菜单栏图标，选择“退出”。

## 开发与贡献

项目使用 Swift 6、SwiftUI、GameController、CoreGraphics 和 AppKit，键码定义来自 Carbon。全部使用 macOS 原生框架，无第三方依赖。

- [用户指南](docs/USER_GUIDE.md)：详细操作说明。
- [开发文档](docs/DEVELOPMENT.md)：构建、测试与开发环境。
- [架构设计](docs/ARCHITECTURE.md)：模块划分与输入处理流程。
- [贡献指南](CONTRIBUTING.md)：参与开发的约定。

欢迎通过 [Issues](https://github.com/welann/InputRelay/issues) 报告问题或提出建议，也欢迎提交 Pull Request。报告问题时请附上 macOS 版本、应用版本或提交号、手柄型号及连接模式，以及复现步骤。

### 自动构建与发布

[GitHub Actions](https://github.com/welann/InputRelay/actions/workflows/release.yml) 会在推送 `main`、提交面向 `main` 的 Pull Request 或手动运行时，执行测试并构建 Apple Silicon（arm64）版本。

每次推送 `main`（或在 `main` 上手动运行）成功后，会自动更新固定的 `continuous` 预发布版本，替换 ZIP 和 `SHA256SUMS.txt`，并记录对应提交和构建链接。下载地址保持不变；构建失败时保留上次成功发布的文件。若构建期间已有更新提交，旧构建会跳过发布，避免覆盖新版。

Pull Request 只测试和构建，不发布 Release。所有构建仍可从 Actions 的 Artifacts 下载，保留 14 天。

发布正式版本时，使用 `v主版本.次版本.修订号` 格式的标签，例如：

```bash
git push origin main
git tag v1.0.0
git push origin v1.0.0
```

请将示例中的版本号替换为尚未使用的版本号。测试和构建成功后，工作流会自动创建 GitHub Release，上传 arm64 ZIP 和 `SHA256SUMS.txt`，并生成发布说明。应用版本号自动取自标签，构建号使用 Actions 运行编号。重新运行同一标签的工作流会更新该 Release 的附件。

工作流使用 GitHub 自带的 `GITHUB_TOKEN`，无需额外配置 Secrets。Developer ID 签名和 Apple 公证尚未接入。

## 许可证

[MIT](LICENSE) · [welann](https://github.com/welann)
