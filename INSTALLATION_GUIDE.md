# InputRelay 安装指南

## 系统要求

- macOS 14.0 或更高版本。预编译版适用于 Apple Silicon（M 系列）Mac。
- macOS GameController 能识别的扩展游戏手柄。目前已实测冰原狼 4，其他型号的兼容性请通过“手柄状态”确认。
- 模拟键盘和鼠标输入需要辅助功能权限。

## 下载发行版

1. 前往 [Releases](https://github.com/welann/InputRelay/releases)，下载版本对应的 `InputRelay-vX.Y.Z-arm64.zip`。如果想体验主分支的最新改动，可以下载[持续构建版](https://github.com/welann/InputRelay/releases/download/continuous/InputRelay-continuous-arm64.zip)。
2. 解压 ZIP，将 `InputRelay.app` 拖入“应用程序”文件夹。
3. 打开应用。当前发行版使用临时签名，尚未经过 Apple 公证。如果 macOS 阻止首次打开，请先确认下载来源，再到“系统设置 → 隐私与安全性”中查看提示。

## 从源码构建

先安装支持 Swift 6.0 的 Xcode Command Line Tools 或 Xcode。用终端执行以下命令。

```bash
git clone https://github.com/welann/InputRelay.git
cd InputRelay
./install.sh release
open "$HOME/Applications/InputRelay.app"
```

安装脚本会构建应用，将其安装到当前用户的 `~/Applications/InputRelay.app` 并注册到 macOS，方便从 Finder 或 Raycast 启动。

如果只想试用构建产物，可以在项目目录执行以下命令，应用会留在 `.build` 下。

```bash
./build.sh release
open .build/InputRelay.app
```

脚本默认使用本地临时签名。已有代码签名证书时，可以用 `CODE_SIGN_IDENTITY` 指定签名身份。SDK 或 SwiftUI 宏插件问题请参考[开发指南](docs/DEVELOPMENT.md)。

## 首次配置

### 授予辅助功能权限

1. 启动 InputRelay，在主窗口点击“打开系统设置”。
2. 在“系统设置 → 隐私与安全性”中找到“系统与 App 保护覆盖”（macOS 27.3 起）或“辅助功能”。点击“+”添加正在使用的 `.app`。按 App 授权时只选择要控制的应用。
3. 切回 InputRelay 检查授权状态。应用会自动刷新。

如果系统设置已开启权限，应用仍提示未授权，请在“高级设置”点击“定位当前应用”，核对实际启动路径。重新构建或更换临时签名的应用后，可能需要移除旧条目，重新添加当前副本，再重启 InputRelay。

### 连接手柄并验证映射

1. 通过蓝牙或 USB 连接手柄。多模式设备请选择 Xbox / XInput 模式。
2. 在“手柄状态”中检查按键、扳机和摇杆反馈。界面按 Xbox 布局显示 LB / RB、LT / RT、View / Menu。
3. 首次运行会创建“全局配置”和“浏览器专用”。默认左摇杆移动鼠标，右摇杆滚动页面。将指针移到可滚动的页面上，轻推两个摇杆分别验证。
4. 点击菜单栏狐狸图标，查看连接状态和当前配置。若菜单显示“恢复映射”，点击它即可重新启用映射。

关闭主窗口后，InputRelay 仍在菜单栏运行。点击狐狸图标可重新打开设置、暂停映射或退出。玩游戏前可先暂停映射，以免手柄同时触发桌面操作。

有关配置复制、应用匹配、锁定配置、按键录入和鼠标拖拽，请参阅[用户指南](docs/USER_GUIDE.md)。

## 更新

到 [Releases](https://github.com/welann/InputRelay/releases) 检查新版本。先从菜单栏退出旧版本，再用解压后的应用替换原路径下的副本。如果使用源码安装，请在更新本地源码后重新执行 `./install.sh release`。重新启动后检查辅助功能权限。

## 卸载

1. 在“高级设置”点击“定位当前应用”，让 Finder 选中正在运行的应用。手动安装通常位于 `/Applications/InputRelay.app`，脚本安装位于 `~/Applications/InputRelay.app`，本地测试副本位于项目的 `.build/InputRelay.app`。
2. 从菜单栏选择“退出”，然后将确认要卸载的应用移到废纸篓。
3. 在系统设置的辅助功能列表中移除对应条目。

配置保存在 `~/Library/Application Support/InputRelay/Profiles/`，同一用户下的不同应用副本共用该目录。如果只想重装或删除多余副本，请保留它。若要一并清除配置，先[备份配置](docs/USER_GUIDE.md#配置备份)，再将该目录移到废纸篓。

## 获取帮助

查看[常见问题](README.md#常见问题)，或在 [GitHub Issues](https://github.com/welann/InputRelay/issues) 中附上 macOS 版本、应用版本、手柄型号和复现步骤。
