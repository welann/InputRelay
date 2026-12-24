# InputRelay 架构

InputRelay 是使用 Swift 6 和 Swift Package Manager 构建的 macOS 菜单栏应用。AppKit 管理菜单栏和窗口，SwiftUI 呈现配置编辑器、手柄状态和权限设置。主要状态由主执行器（`@MainActor`）上的 [ConfigurationEngine](../InputRelay/Sources/Core/ConfigurationEngine.swift) 和 [GamepadManager](../InputRelay/Sources/Core/GamepadManager.swift) 管理。

```text
NSWorkspace 前台应用变化 ──→ ConfigurationEngine ←── 菜单栏与配置编辑器
                                    ↕
                               ProfileStore ←── 首次加载 DefaultProfiles

GCController.extendedGamepad → GamepadManager
                               ├─ 新按键事件 → 映射录入
                               ├─ 状态快照   → 手柄状态视图
                               └─ 按键变化与摇杆采样 → ConfigurationEngine
                                                      ├─ 键盘与鼠标 → CGEvent
                                                      └─ 自定义脚本 → /bin/sh
```

## 启动与退出

[AppDelegate](../InputRelay/Sources/App/InputRelayApp.swift) 启动权限监测，初始化配置引擎并注册输入处理回调，然后启动手柄监听，由 [MenuBarManager](../InputRelay/Sources/App/MenuBarManager.swift) 创建菜单栏入口并打开主窗口。关闭窗口后应用继续运行。正常退出时，配置引擎结束拖拽、尝试写入待保存的配置，并等待在途的键鼠事件序列发送完毕。

[PermissionManager](../InputRelay/Sources/Utilities/PermissionManager.swift) 每秒及应用重新激活时检查辅助功能授权和键鼠事件发送权限。读取标准手柄通过 GameController 完成。

[EventDestination](../InputRelay/Sources/Utilities/EventDestination.swift) 区分全局、按应用和禁止发送三种情况。macOS 27.3 起，按应用授权时先用前台应用的 Bundle ID 检查访问范围，快捷键的按下与松开固定发送到同一进程，鼠标交由系统会话分发。被拒绝时不会改用全局 HID。辅助功能检查不提供实际投递回执。

## 手柄输入与动作执行

`GamepadManager` 开启后台事件监听，每次使用一个支持 `extendedGamepad` 的手柄。设备断开时先将旧输入归零，再接管其他可用手柄。输入值变化回调在主队列更新按键状态和两根摇杆的二维向量。

| 输入路径 | 处理方式 |
| --- | --- |
| 实体按键 | 按下时查找当前配置中该按键已启用的映射。扳机超过 0.5 触发，降至 0.2 或以下才松开，避免在阈值附近重复触发。 |
| 摇杆 | 连接手柄、启用映射、有当前配置且有效摇杆越过死区时，按显示器刷新率以 60–120 Hz 读取缓存向量。按实际时间间隔计算位移，摇杆回中时停止计时。 |
| 映射录入 | [MappingEditorSheet](../InputRelay/Sources/Views/MappingEditorSheet.swift) 订阅新按键事件。编辑期间停止常规按键分发与摇杆输出，并结束已有拖拽。 |
| 状态显示 | 手柄状态页打开、应用处于前台且有可见窗口时，最多每秒刷新 30 次，仅在输入状态变化时更新快照。 |

[MouseSimulator](../InputRelay/Sources/Core/MouseSimulator.swift) 对控制指针的摇杆应用径向死区和速度曲线，对滚轮只取纵轴并过滤死区。每帧合并左右摇杆的输出，保留小数位移与滚动量。[DesktopGeometry](../InputRelay/Sources/Utilities/DesktopGeometry.swift) 将指针约束在实际显示器范围内。

[KeyboardSimulator](../InputRelay/Sources/Core/KeyboardSimulator.swift) 先构造完整的按下与逆序松开事件。快捷键、鼠标点击和拖拽共用 [InputEventSequence](../InputRelay/Sources/Utilities/InputEventSequence.swift) 的串行队列，普通指针移动与滚动直接发送。

**按住左键拖拽**由引擎记录发起按键。鼠标模拟器发送左键按下事件，移动时发送 `leftMouseDragged`，松开原按键时发送左键抬起事件。暂停映射、切换配置、移除该绑定、手柄断开或退出应用也会结束拖拽。

**自定义脚本**由引擎通过 `Process` 启动 `/bin/sh -c`，按当前用户身份执行。绑定触发时没有额外确认，使用外部配置前应先检查其中的脚本。

## 配置匹配与锁定

引擎读取前台应用，并通过 `NSWorkspace` 监听后续切换。[Profile.preferredProfile](../InputRelay/Sources/Models/Profile.swift) 按以下优先级选择配置。同级冲突时取 UUID 字符串排序最靠前的配置。

1. Bundle ID 精确匹配。
2. 应用名称完全匹配。
3. 应用名称包含规则文字。
4. 带有 `isGlobal` 标记的全局配置。

没有匹配项时清空当前配置并停止映射输出。菜单栏勾选“锁定当前配置”后，引擎继续记录前台应用，暂停自动切换。取消锁定或删除当前配置时立即按记录的应用重新匹配。

当前配置 ID、锁定状态和映射开关由引擎在内存中维护。切换配置无需写入 JSON。旧文件缺少 `isGlobal` 时，解码器根据“全局配置”这一名称识别全局配置。保存标记后，改名不会改变其全局身份。

## 配置存储与模板

[ProfileStore](../InputRelay/Sources/Core/ProfileStore.swift) 在 `~/Library/Application Support/InputRelay/Profiles/` 中按配置保存 JSON 文件。

- **读取**按文件名排序，记录每个 ID 对应的实际路径。解码失败或 ID 重复时跳过该文件、保留原件并报告警告。删除最后一份配置时写入 `.empty`，避免下次启动重新创建默认配置。
- **保存**使用原子写入。名称和摇杆设置的连续编辑立即更新内存，停止编辑 300 毫秒后合并写入。重新加载前会先尝试保存待写入的改动。
- **首次启动**在目录中没有 JSON 文件且没有 `.empty` 标记时，由 [DefaultProfiles](../InputRelay/Sources/Core/DefaultProfiles.swift) 创建全局配置并加载[浏览器预设](../InputRelay/Resources/Presets/browser.json)。
- **新建与复制**由[配置管理界面](../InputRelay/Sources/Views/ProfileManagementView.swift)发起。新建时可从空白、浏览器或[视频播放器预设](../InputRelay/Resources/Presets/video-player.json)开始，模板会跳过已有的相同应用规则。缺少全局配置时也可重新创建。复制现有配置会为配置和映射生成新 ID，保留按键及摇杆设置，清空应用规则和全局标记，当前激活配置保持不变。

构建与实机验证见[开发指南](DEVELOPMENT.md)，行为测试见 [Tests/InputRelayTests](../Tests/InputRelayTests)。
