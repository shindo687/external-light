# 外屏亮度 · ExternalLight

[English](README.en.md) · [下载 Mac 版](https://github.com/shindo687/external-light/releases/latest) · [反馈兼容性](https://github.com/shindo687/external-light/issues)

合上 MacBook，用外接键盘按 **⌃⌥↓** 调暗显示器，按 **⌃⌥↑** 调亮。也可以点菜单栏的太阳图标，拖动滑块精细调节。应用通过 DDC/CI 修改显示器自己的亮度设置，退出后仍保留最后一次调节的亮度。

<img src="Docs/menu.png" alt="菜单栏控件显示外屏名称 U2777B、亮度 90%、调节滑块和快捷键提示" width="284">

## 怎么用

| 操作 | 效果 |
| --- | --- |
| <kbd>Control</kbd> + <kbd>Option</kbd> + <kbd>↓</kbd> | 降低约 5 个百分点，按住可连续调暗 |
| <kbd>Control</kbd> + <kbd>Option</kbd> + <kbd>↑</kbd> | 提高约 5 个百分点，按住可连续调亮 |
| 点太阳图标，拖动滑块 | 查看屏幕名称和当前亮度，按 0–100% 调节 |
| 取消勾选「启用快捷键」 | 释放这两个组合键，保留菜单栏滑块 |
| 选择「重新检测显示器」 | 重新查找外屏并读取亮度 |
| 勾选「登录时启动」 | 登录后自动运行，默认关闭 |

Windows 布局的外接键盘通常使用 **Ctrl + Alt + 方向键**。实际键位取决于 macOS 的修饰键映射。使用快捷键时，菜单栏会短暂显示目标百分比。打开菜单会重新读取硬件值。

## 我的显示器能用吗？

- **Mac** 需要 Apple 芯片。构建目标为 macOS 13 或更高版本。已在 M4、macOS 26.6.2、HDMI 直连 AOC U2777B 的合盖环境中验证亮度读写。其他型号和系统版本的兼容性取决于具体连接。
- **显示器** 需要支持并启用 DDC/CI。线缆、扩展坞和转接器都要能传递控制命令。即使能正常显示画面，控制通道也可能不可用。
- **选屏规则** 同时接入多台外屏时，只控制 macOS 屏幕列表中的第一台外屏。开盖后会跳过内置屏。当前版本没有逐屏选择、软件遮罩或音量调节。
- **唤醒和重连** 系统报告显示器变化或唤醒后，应用会重新检测，并在尚未读到亮度时重试。

## 安装

1. 从 [Releases](https://github.com/shindo687/external-light/releases/latest) 下载名称以 `arm64.zip` 结尾的应用包，解压并将「外屏亮度.app」放进「应用程序」。
2. 打开应用，在菜单栏找到太阳图标。应用没有 Dock 窗口。
3. 打开菜单，确认出现外屏名称和百分比，再试一下快捷键。

预编译版本使用本地临时签名，未经 Apple 公证。macOS 可能拦截启动。可以核对同一版本提供的 SHA-256 文件，也可以直接从源码构建。应用无需联网或登录账号，快捷键使用系统的热键注册接口。

### 从源码构建

在 Apple 芯片 Mac 上准备好 Xcode Command Line Tools，然后执行以下命令。仓库内已包含固定版本的 m1ddc，无需安装 Homebrew 依赖。

```sh
git clone https://github.com/shindo687/external-light.git
cd external-light
make
open build/外屏亮度.app
```

## 常见问题

**菜单显示「无法读取亮度」怎么办？**

先选「重新检测显示器」。检查显示器自身菜单里的 DDC/CI 开关，使用扩展坞时可以试一次直连。应用只有在能读取有效亮度范围时才会启用调节。

**滑块有效，快捷键没反应？**

确认「启用快捷键」已勾选，检查键盘修饰键映射，以及其他应用是否使用了同一组合键。建议只运行一个亮度控制工具。

**如何确认调的是硬件亮度？**

拖动滑块后，查看显示器自身菜单中的亮度值。也可以在项目目录运行 `make status`，查看硬件返回的当前值和最大值。该命令只读。

## 工作原理与测试

`Sources/Main.m` 管理菜单栏和登录启动。`Sources/LightControl.m` 选择外屏、处理热键并合并拖动时的连续请求。`Sources/Transport.m` 用显示器 UUID 调用随应用打包的 [m1ddc](https://github.com/waydabber/m1ddc)，通过 DDC/CI 写入亮度参数 `0x10`，随后回读结果。m1ddc 依赖 macOS 私有接口，系统更新可能影响兼容性。

| 命令 | 用途 |
| --- | --- |
| `make test` | 用模拟程序检查数据解析、范围和失败处理，无需显示器 |
| `make check-display` | 从真实外屏读取亮度并检查控制器状态，不写入 |
| `make test-hardware` | **会短暂改变外屏亮度**。先退出应用，保持显示器连接。要求最大值为 100、当前值至少 10。测试后尝试恢复并核对原值 |
| `make package` | 构建应用、运行模拟测试，在 `build/` 生成 ZIP 和 SHA-256 文件 |

第三方组件 m1ddc 的版本和 MIT 许可见 [Vendor](Vendor/README.md)。该许可仅适用于 m1ddc。
