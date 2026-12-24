# MicRelay

[English](README.md) · [MIT 许可证](LICENSE)

适用于 macOS 13 及以上。本地构建采用临时签名，未做公证。应用包中只有一个 Swift 可执行文件。语音识别、录音与粘贴仍由 Spokenly 或 Typeless 负责。运行时无需安装 Karabiner、Python、Node 或命令行工具。

## 构建与安装

请先安装支持 Swift 5.9 或以上版本的 Xcode 或命令行工具。

```sh
git clone https://github.com/yiios/dji-mic-dictation.git
cd dji-mic-dictation
swift test
./build.sh
open .build
```

将生成的 `MicRelay.app` 拖到「应用程序」再打开。重新构建或移动应用后，系统可能要求重新授权。

## 首次启用

1. 在 Spokenly 或 Typeless 中设置单按 Fn 开始和停止的设置，确认已开启听写历史。先用它完成一次普通听写。菜单会按本机可读的历史记录列出可用软件。
2. 首次启动默认暂停。在菜单栏点麦克风图标，分别点「按键控制权限…」和「输入监控权限…」，在系统设置中允许 MicRelay。按键控制页在部分英文系统中显示为 System & App Protection Override，旧版叫 Accessibility。已授权给 Karabiner 的权限只属于原程序。根据系统提示退出并重开 MicRelay。
3. 如果从旧版迁移，等当前听写结束，从 Karabiner-Elements 菜单选择退出。无需卸载或删除配置。仅关闭设置窗口可能仍会运行旧规则。若需要保留其他映射，可切到不含旧听写规则的配置，并让 Karabiner 忽略 DJI 接收器。
4. 在 MicRelay 菜单里确认已选中你使用的语音软件，点击「启用 Fn 和 DJI」。重新打开菜单，连接接收器时应看到「DJI · 已接管」。如果显示接管失败，检查输入监控和设备占用，再点「重新连接」。没接设备时可只用 Fn。

## 先在空白文本中测试

打开文本编辑，新建空白文稿。第一次短按 Fn 启动，第二次停止。文字出现后，在三秒倒计时内第三次短按，预期只换一行。再用 DJI 按钮重复。确认后再到 Codex 使用，那里回车可能直接提交消息。

| 操作 | 效果 |
| --- | --- |
| 转写中按一次 | 预确认，检测到结果后自动回车一次 |
| 预确认后、结果到达前再按一次 | 取消预确认并结束本轮 |
| 等待时按 Esc 或手动回车 | 取消 MicRelay 本轮操作，原按键继续传给前台 |
| 文字出现后三秒不按 | 保留文字，结束本轮 |
| 前台应用变更或目标进程重启 | 检测到变化时放弃回车 |

Spokenly 最多等 6 秒，Typeless 最多等 30 秒。历史写入和界面粘贴有时间差，预确认依靠历史变化和短暂延迟。首次建议等文字可见后再按。发回车时检查前台应用和进程号，无法区分同一进程里的不同对话或输入框。请勿在本轮内切换对话。终端也走前台回车，不会单独寻址 tmux 窗格。

默认前两次实体 Fn 直接传给语音软件，DJI 会模拟 Fn。若实体 Fn 可用而 DJI 无法启停，可在语音软件中把听写切换键改为 Control + Option + D，再在 MicRelay 中勾选「用 ⌃⌥D 触发听写」。两端需要一致。此设置按语音软件分别保存。

## 旧版迁移与回退

[旧版源码](https://github.com/yiios/dji-mic-dictation/tree/112ed8e42f0d282f9088f6c2c267e13ba026b7bd)保留在 Git 历史中。以下回退步骤适用于仍保留旧版的用户。

在没有录音时点「暂停并释放设备」，再打开 Karabiner-Elements 并恢复原配置。如果改过语音软件的快捷键，也切回 Fn。MicRelay 不写入 Karabiner 的配置。选择「退出 MicRelay」会退出程序，已启用时直接退出会记住偏好，下次打开时重新检查冲突和权限。

## 设备与隐私

只独占 DJI Mic Mini 接收器的消费控制接口（11427 / 16401，页 0x0C，用途 0x01），识别音量加按钮的按下沿（0xE9）。独占期间该接口的其他媒体键也可能受影响。独立键盘音量键不参与 DJI 匹配。外接键盘原先通过 Karabiner 映射出的 Fn 会随原映射停用，请使用真实 Fn。

MicRelay 在本机判断按键、前台应用和语音软件历史状态，不保存键入内容或转写副本，不读取剪贴板，不联网。调试时可运行应用包内的可执行文件并加 --diagnose。诊断只枚举设备、检查旧规则和权限、判断历史路径是否可读，不接管设备。终端进程权限可能与从访达打开的应用不同，以应用菜单勾选状态为准。

## 开发与验证

安装 `shfmt` 和 `shellcheck` 后运行 `scripts/validate.sh`，可检查脚本和 plist、运行 Release 测试、构建应用并验证签名、动态库与只读诊断。

Spokenly 适配器读取本地 JSON 历史。Typeless 适配器需要 `typeless.db` 中的 `history` 表包含 `updated_at` 和 `status` 字段。若软件版本更改了历史格式，需要更新对应适配器。

## 添加语音软件

在 Sources/MicRelay 中实现 DictationAdapter，定义名称、可用性、触发键和超时。snapshot(for:) 在开始时记录历史基线，返回供后台轮询的闭包，只需要报告 waiting、ready 或 cancelled。把适配器加入 Relay.swift 的 Adapters.all，菜单和会话会自动使用它。测试中的 Third 展示了独立快捷键与异步预确认流程。会话、按键拦截和发送逻辑无需读取软件自己的历史格式。
