<div align="center">

<img src="assets/banner-zh.png" alt="MicRelay — 原生 macOS 菜单栏语音听写与确认发送工具" width="100%" />

<h1>MicRelay</h1>

<p><strong>按一次说话，再按落字，第三次确认发送回车 ↵</strong></p>

<p>
  <a href="https://github.com/yiios/dji-mic-dictation/actions/workflows/ci.yml"><img src="https://github.com/yiios/dji-mic-dictation/actions/workflows/ci.yml/badge.svg" alt="CI" /></a>
  <a href="https://github.com/yiios/dji-mic-dictation/releases"><img src="https://img.shields.io/github/v/release/yiios/dji-mic-dictation?include_prereleases&label=Release&color=38BDF8" alt="Release" /></a>
  <img src="https://img.shields.io/badge/macOS-13%2B%20Universal-111827?logo=apple&logoColor=white" alt="macOS 13+ Universal" />
  <img src="https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white" alt="Swift 5.9+" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-34D399" alt="MIT 许可证" /></a>
</p>

<p>
  <strong>简体中文</strong> · <a href="README_EN.md">English</a> ·
  <a href="#交互流程">交互流程</a> ·
  <a href="#下载与安装">下载与安装</a> ·
  <a href="#首次启用">首次启用</a> ·
  <a href="#ci-与自动打包发布">自动打包与发布</a> ·
  <a href="#开发与扩展">开发与扩展</a>
</p>

</div>

---

**MicRelay** 是一款轻量级原生 macOS 菜单栏应用，通过键盘 **Fn 键** 或 **DJI Mic Mini** 无线麦克风实体按钮，串联起「启动听写 → 停止转写 → 确认发送回车 (`↵`)」的完整语音输入流。录音、识别与粘贴仍由 **Spokenly** 或 **Typeless** 负责，MicRelay 仅只读监听本地历史状态，提供极简悬浮倒计时 HUD 与焦点安全的回车发送。

无需安装 Karabiner-Elements，无需 Python、Node.js 或任何后台脚本守护进程——应用包内仅包含一个基于 macOS 系统框架构建的原生 Swift 可执行文件。

## 核心特性

| 特性 | 说明 |
| :--- | :--- |
| **纯原生单文件** | 基于 Swift 5.9+ 与 macOS 原生系统框架 / SQLite 构建，支持 Apple Silicon 与 Intel 双架构 Universal 二进制。 |
| **Fn 与 DJI 双触发** | 单独使用物理 **Fn** 即可工作；接入 **DJI Mic Mini** 接收器后自动独占其消费控制按钮（`11427 / 16401`），不影响正常键盘音量键。 |
| **适配 Spokenly / Typeless** | 内置 Spokenly（本地 JSON 历史）与 Typeless（`typeless.db`）只读适配器，架构开放易于扩展新语音软件。 |
| **转写中预确认与撤销** | 文字还在转写时提前再按一次即可「预确认」，落字后自动回车；触发前再按一次或按 `Esc` 立即取消。 |
| **焦点安全防误发** | 发送回车前严格校验前台应用 Bundle ID 与进程号（PID），切换应用或进程重启时自动拦截，绝不误发。 |
| **菜单栏矢量图标 + HUD** | 定制单色矢量菜单栏状态图标（自动适配浅/深色模式），搭配暗色磨砂倒计时悬浮条与可选提示音。 |

---

## 交互流程

<div align="center">
  <img src="assets/workflow-zh.png" alt="MicRelay 三段式听写与发送流程图" width="100%" />
</div>

| 操作 | 效果 |
| :--- | :--- |
| **第 1 次短按**（`Fn` / DJI） | 触发 Spokenly 或 Typeless 开始听写，同时记录只读历史基线快照。 |
| **第 2 次短按** | 停止录音并等待文字落字（Spokenly 最多等 **6 秒**，Typeless 最多等 **30 秒**）。 |
| **第 3 次短按（文字已落字）** | 在 **3.0 秒** 悬浮倒计时窗口内发送一次 **回车 (`↵`)**。 |
| **第 3 次短按（仍在转写中）** | **预确认**：排队一次回车，检测到转写结果落字后自动发送。 |
| **结果到达前再按一次** | 取消预确认并结束本轮。 |
| **等待时按 `Esc` 或手动回车** | 立即取消 MicRelay 本轮操作，原按键继续正常传给前台应用。 |
| **落字后 3 秒不做操作** | 悬浮窗静默关闭，保留已粘贴文字，不发送回车。 |

> **备用快捷键（`⌃⌥D`）：** 默认前两次实体 `Fn` 直接透传给语音软件，DJI 按钮负责模拟 `Fn`。若你的语音软件无法响应模拟的 `Fn`，可在语音软件中将听写切换键绑定为 **Control + Option + D**，并在 MicRelay 菜单勾选 **用 ⌃⌥D 触发听写**（按语音软件独立记住）。

---

## 下载与安装

> 本项目为免费开源社区构建（采用本地临时签名，未经付费 Apple 公证）。推荐使用下方 **方式一** 或 **方式二**，可实现**零 Gatekeeper 拦截弹窗**一键安装与更新。

### 方式一：一行命令安装 / 更新（推荐）

自动拉取最新 Universal 版本、校验 **SHA-256** 完整性、解除隔离属性并安装到 `/Applications/MicRelay.app`：

```sh
curl -fsSL https://raw.githubusercontent.com/yiios/dji-mic-dictation/main/scripts/install.sh | bash
```

### 方式二：Homebrew Cask 安装

内置 `postflight` 自动清除隔离标记，安装后直接双击可用：

```sh
brew tap yiios/micrelay https://github.com/yiios/dji-mic-dictation
brew install --cask micrelay
```

### 方式三：手动下载 `.dmg` 安装包

1. 前往 [**GitHub Releases**](https://github.com/yiios/dji-mic-dictation/releases) 下载最新的 **`MicRelay-<version>-macos-universal.dmg`**。
2. 打开 `.dmg`，将 **`MicRelay.app`** 拖入 **`Applications`（应用程序）**（镜像内也附带了 `首次打开说明 - First Launch.txt`）。
3. 首次打开若遇到 macOS 隔离拦截，任选其一放行：
   - **终端放行（最快）：**
     ```sh
     xattr -dr com.apple.quarantine /Applications/MicRelay.app && open /Applications/MicRelay.app
     ```
   - **图形界面放行（无需终端）：** 先尝试双击打开一次，随后进入 **系统设置 → 隐私与安全性**，在页面底部找到 MicRelay 点击 **仍要打开**。

### 方式四：从源码本地构建

需要 **macOS 13 及以上**，以及支持 **Swift 5.9+** 的 Xcode 或 Command Line Tools。

```sh
git clone https://github.com/yiios/dji-mic-dictation.git
cd dji-mic-dictation

# 运行单元测试并构建 .build/MicRelay.app
swift test
./build.sh
open .build
```

**本地开发签名**。如需固定个人开发证书，先在 Xcode 中确认个人团队，再从下列命令的输出中选择对应证书的 40 位指纹。同名证书可能属于不同团队。

```sh
security find-identity -v -p codesigning
git config --local micrelay.developmentIdentity "<个人开发证书的完整指纹>"
./build.sh
```

配置只保存在当前仓库的本地 Git 配置中，构建和打包都会使用它。若环境变量 `CODESIGN_IDENTITY` 与固定值冲突，构建会停止。用 `git config --local --unset micrelay.developmentIdentity` 可取消固定。未配置时沿用环境变量，默认使用临时签名。

从临时签名切换到个人签名时，macOS 可能要求重新授权一次。后续保持相同的签名身份与应用标识可减少重复授权。个人开发构建仅供本机测试，应用签名中包含开发者证书信息。

如需在本地打包可分发的 Universal（`arm64` + `x86_64`）`.dmg`、`.zip` 及 `SHA256SUMS.txt`：

```sh
scripts/package.sh --output dist --universal
```

---

## 首次启用

1. **配置语音软件**：在 **Spokenly** 或 **Typeless** 中将「单按 Fn」设为开始/停止听写，确认已开启听写历史，并先手动完成一次普通听写，让 MicRelay 识别到本机历史记录。
2. **完成两项系统授权**。从「应用程序」启动 MicRelay。首次缺少权限时会显示「权限设置」，也可从菜单栏打开。分别允许「输入监控」和「按键控制」。macOS 27 上请在「隐私与安全 → System & App Protection Override」核实 MicRelay 的全局控制权限。此权限能控制其他应用并访问其中的数据。
   > 窗口打开时会自动复查。若你已请求启用，授权就绪后会尝试自动启动监听。首次设置请点击「启用 Fn 和 DJI」。按系统要求退出并重开后若仍未生效，可在对应列表中移除旧条目，再用「+」添加「在访达中显示应用」指向的版本。
3. **从旧版 Karabiner 迁移**：如之前使用过旧版脚本，请从菜单栏退出 **Karabiner-Elements**（或切到不含 `dictation-enter.sh` 规则的配置并让其忽略 DJI 接收器）。MicRelay 会自动检测旧规则冲突，且绝不改动你的 Karabiner 配置。
4. **先在空白文本中测试**：在菜单选中你的语音软件，点击 **启用 Fn 和 DJI**。连接接收器时菜单应显示 **`DJI · 已接管`**（未接设备时可直接单用 Fn）。建议先在「文本编辑」空白文档中测试完整三按流程，确认符合预期后再用于 Codex、聊天软件等回车即提交的场景。
5. **登录时启动**（可选） 在 MicRelay 菜单中勾选 **登录时启动**，下次登录 Mac 后会自动打开 MicRelay。若系统要求批准，请在「系统设置 → 通用 → 登录项与扩展」中允许它。取消勾选不会退出当前应用，暂停 Fn 和 DJI 监听也会保留登录项。

---

## CI 与自动打包发布

仓库内置两套 macOS GitHub Actions 自动化流水线，确保每次提交都可验证、每次发版都可一键出包：

- **持续集成 ([`.github/workflows/ci.yml`](.github/workflows/ci.yml))** — 每次 PR 与推送至 `main` 自动执行：
  1. **`lint`**：检查 Shell 脚本语法与格式（`bash -n`、`shfmt -d`、`shellcheck`）、`Casks/micrelay.rb`、`Info.plist` 与 Swift Package 清单。
  2. **`test`**：Release 模式下运行全部 Swift 单元测试。
  3. **`smoke-test`**：构建 `MicRelay.app`，校验代码签名、应用图标、菜单栏矢量资源、系统动态库依赖与 `--diagnose` 只读诊断。
  4. **`package`**：构建 Universal（`arm64` + `x86_64`）`.dmg`、`.zip` 与 `SHA256SUMS.txt`，并上传为 GitHub Actions 构建产物，可直接下载体验。
- **自动发版 ([`.github/workflows/release.yml`](.github/workflows/release.yml))** — 推送 `v*` 标签或手动触发 `workflow_dispatch`：
  ```sh
  git tag v0.2.0
  git push origin v0.2.0
  ```
  自动执行全套验证、同步版本号至 `Info.plist`、生成 Universal `.dmg` + `.zip` + `SHA256SUMS.txt` 并发布到 **GitHub Releases**。如后续在仓库 Secrets 中配置了 `MACOS_CERTIFICATE_P12`、`MACOS_CERTIFICATE_PASSWORD`、`CODESIGN_IDENTITY` 及公证凭据，将自动启用 Developer ID 正式签名与公证；未配置时无缝回退为 Ad-hoc 临时签名。

---

## 隐私、设备边界与排查

<details>
<summary><strong>隐私说明与只读诊断命令</strong></summary>

- MicRelay 全程 100% 本地运行：不联网、不读取剪贴板、不保存键入内容或转写副本。
- 排查问题时可运行应用包内的只读诊断（仅枚举设备、检测旧规则、权限与历史路径，不接管硬件也不发按键）：
  ```sh
  /Applications/MicRelay.app/Contents/MacOS/MicRelay --diagnose
  ```
- 终端子进程权限可能与从「访达」直接打开的应用不同，实际授权状态请以菜单栏勾选为准。

</details>

<details>
<summary><strong>硬件接管与发送边界</strong></summary>

- **焦点校验**：发回车前检查前台应用和进程号（PID），但无法区分同一进程里的不同标签页、对话或 tmux 窗格，请勿在等待落字期间切换对话。
- **落字时序**：语音软件写入历史与界面实际粘贴之间存在极短时间差，预确认已内置短暂缓冲延迟；初次使用建议等文字可见后再按确认。
- **DJI 消费接口**：仅独占 DJI Mic Mini 接收器的消费控制接口（`vendor 11427` / `product 16401`，页 `0x0C`，用途 `0x01`），识别音量加按下沿（`0xE9`）；独立键盘音量键不受影响。
- **实体 Fn 键**：若外接键盘原先依赖 Karabiner 将其他键映射为 Fn，停用旧映射后需使用真实物理 Fn 键。
- **旧版回退**：在未录音状态下点「暂停并释放设备」后即可随时切回 Karabiner-Elements。旧版 Karabiner 源码归档在 Git 历史 [`112ed8e`](https://github.com/yiios/dji-mic-dictation/tree/112ed8e42f0d282f9088f6c2c267e13ba026b7bd)。

</details>

---

## 开发与扩展

### 本地完整校验

安装 `shfmt` 和 `shellcheck` 后运行仓库校验脚本：

```sh
brew install shfmt shellcheck
scripts/validate.sh
```

### 扩展新的语音软件

在 [`Sources/MicRelay/Session.swift`](Sources/MicRelay/Session.swift) 中实现 `DictationAdapter` 协议（定义名称、可用性、触发键与超时，`snapshot(for:)` 返回仅需报告 `.waiting` / `.ready` / `.cancelled` 的轮询闭包），并在 [`Sources/MicRelay/Relay.swift`](Sources/MicRelay/Relay.swift) 的 `Adapters.all` 中注册即可自动接入菜单与状态机。可参考 [`Spokenly.swift`](Sources/MicRelay/Spokenly.swift)、[`Typeless.swift`](Sources/MicRelay/Typeless.swift) 与 [`RelayTests.swift`](Tests/MicRelayTests/RelayTests.swift)。

---

<div align="center">
  <sub>MIT License · 为 macOS 原生打造</sub>
</div>
