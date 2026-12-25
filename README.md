# QuickTranslateOverlay

**从网页到 PDF，从 Word 到聊天窗口，都能用同一个快捷键划词翻译。**

QuickTranslateOverlay 在电脑后台运行，不依赖特定浏览器或文件格式，也不用给每个应用单独装插件。只要能用鼠标选中文字，且应用允许读取或复制选区，通常就能直接翻译。

选中文字，按下快捷键，译文就会出现在屏幕右上角。点一下弹窗外，接着读，不用来回切换窗口。

中文译成英文，其他语言译成简体中文。单独选中英文单词，还能看到音标、词性和中文释义。

## 下载

| 系统 | 安装包 | 划词翻译 |
| --- | --- | --- |
| Windows 10 / 11 · x64，默认安装需 D 盘 | [**下载 Windows 版**](https://github.com/zhangmaite/QuickTranslateOverlay/releases/download/v2026.12.25/QuickTranslateOverlay_DeepSeekV4.1Flash_Windows_x64_2026-12-02.zip) | <kbd>Ctrl</kbd> + <kbd>Alt</kbd> + <kbd>Q</kbd> |
| macOS 13 及以上 · Apple 芯片和 Intel 通用 | [**下载 Mac 版**](https://github.com/zhangmaite/QuickTranslateOverlay/releases/download/v2026.12.25/QuickTranslateOverlay_macOS_Universal.zip) | <kbd>Control</kbd> + <kbd>Option</kbd> + <kbd>Q</kbd> |

[版本说明](https://github.com/zhangmaite/QuickTranslateOverlay/releases/tag/v2026.12.25) · [文件校验值](https://github.com/zhangmaite/QuickTranslateOverlay/releases/download/v2026.12.25/SHA256SUMS.txt) · [反馈问题](https://github.com/zhangmaite/QuickTranslateOverlay/issues)

## 试试看

> Bees collect **nectar** from flowers and bring it back to the hive to make honey.

| 选中 **nectar**，查发音和词义 | 选中整句，直接看译文 |
| --- | --- |
| ![nectar 的音标及花蜜等中文释义](docs/images/word.png) | ![蜜蜂从花朵中采集花蜜，带回蜂巢酿成蜂蜜。](docs/images/sentence.png) |

*Windows 版弹窗示例。程序会尽量结合选区附近的文字判断词义，实际译文可能有所不同。*

## 第一次使用

QuickTranslateOverlay 本身免费，翻译通过 DeepSeek V4.1 Flash 完成，需要联网并使用自己的 API Key。

我每月大约发起 50～100 次翻译请求，按平时的用量估算，**一个月大约花一毛钱**。经常翻译长文时会多一些，具体按 [DeepSeek 的计费标准](https://api-docs.deepseek.com/zh-cn/quick_start/pricing/) 结算。

登录 [DeepSeek 开放平台](https://platform.deepseek.com/)，[充值](https://platform.deepseek.com/top_up) 后在 [API Keys 页面](https://platform.deepseek.com/api_keys) 创建并复制密钥，按下面对应系统的步骤保存。请勿将密钥发给他人。

### Windows 安装

1. 完整解压 ZIP，双击 `安装并设置API密钥.cmd`。无需另装 .NET。
2. 粘贴自己的 API Key，按回车确认。输入时不显示字符，属于正常现象。
3. 看到系统托盘图标后，在其他应用中选中文字，按 **Ctrl + Alt + Q**。

默认安装到 `D:\QuickTranslateOverlay`，登录 Windows 时自动启动。取词会通过复制操作更新剪贴板。

### Mac 安装

1. 解压 ZIP，把 `QuickTranslateOverlay.app` 拖入“应用程序”后再打开。应用图标会出现在屏幕顶部菜单栏。
2. 在设置中粘贴 API Key 并点“保存”。点击“打开辅助功能设置”，允许 QuickTranslateOverlay 读取选区。可按需勾选“登录 Mac 时启动”。
3. 在其他应用中选中文字，按下并松开 **Control + Option + Q**（⌃⌥Q）。

若不想授权辅助功能，可以先手动复制文字，再从菜单栏选择“翻译剪贴板”。直接读取选区失败时，快捷键会尝试模拟 ⌘C，可能更新剪贴板。

> **首次打开提示**　Windows 版未使用商业代码签名，可能显示“未知发布者”。Mac 版采用临时签名，未经 Apple Developer ID 签名和公证。请从本仓库下载并核对文件来源。若 Mac 提示无法验证开发者，请参阅 [Apple 官方说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)。

## 隐私

触发翻译时，选中文字和可读取的附近内容会发送给 DeepSeek。请留意选区周围是否含密码、个人信息或保密资料。

- **Windows** 可能附带当前程序名、窗口标题和最多约 5,000 个字符的上下文。密钥保存在当前用户环境变量 `DEEPSEEK_API_KEY` 中，同一用户下运行的其他程序可能读取它。
- **Mac** 默认附带最多 1,600 个字符的上下文，可在设置中关闭。“翻译剪贴板”仅提交剪贴板文字。密钥保存在本机钥匙串中。

## 常见问题

<details>
<summary>按了快捷键没反应，或提示读不到选区</summary>

先确认托盘或菜单栏中有应用图标，再用普通网页上的文字测试。检查快捷键是否被其他应用占用。尝试重新选中文字，按下并松开快捷键。

- **Windows** 某些以管理员身份运行的应用会阻止自动复制。只有图片的扫描件也无法直接划词。
- **Mac** 在“系统设置 → 隐私与安全性 → 辅助功能”检查授权，必要时退出后重新打开，或使用“翻译剪贴板”。

</details>

<details>
<summary>密钥无效、余额不足或请求过于频繁</summary>

- **401**　检查密钥是否复制完整。Windows 可重新运行安装脚本，Mac 可从菜单栏打开设置更换密钥。
- **402**　检查 [DeepSeek 账户余额](https://platform.deepseek.com/top_up)，确认充值账户与密钥所属账户一致。
- **429**　稍等片刻再试。

</details>

<details>
<summary>怎样校验下载的 ZIP？</summary>

下载 [SHA256SUMS.txt](https://github.com/zhangmaite/QuickTranslateOverlay/releases/download/v2026.12.25/SHA256SUMS.txt)，在下载目录中运行对应命令，对照同名 ZIP 的 SHA-256 值。若不一致，请勿安装。

**Windows PowerShell**

```powershell
Get-FileHash -Algorithm SHA256 .\QuickTranslateOverlay_DeepSeekV4.1Flash_Windows_x64_2026-12-02.zip
```

**Mac 终端**

```bash
shasum -a 256 QuickTranslateOverlay_macOS_Universal.zip
```

</details>

<details>
<summary>如何卸载？</summary>

- **Windows** 右键托盘图标退出程序。按 Win + R，输入 `shell:startup`，删除 QuickTranslateOverlay 快捷方式。确认安装目录中没有要保留的文件后，删除安装目录。若其他程序不再使用 `DEEPSEEK_API_KEY`，可在当前用户的环境变量中删除它。
- **Mac** 在设置中移除密钥并关闭登录启动，退出后将应用移到废纸篓，再撤销辅助功能权限。

</details>

<details>
<summary>如何从源码构建 Mac 版？</summary>

安装 Xcode 并选择其命令行工具，在仓库根目录运行 `bash macos/build.sh`。脚本会运行离线测试、编译 arm64 和 x86_64 两个架构，合并并验证压缩包。可选参数 `--smoke-test` 会尝试注册快捷键并短暂打开弹窗，测试前请先退出正在运行的实例。

</details>

遇到其他问题？请[提交问题](https://github.com/zhangmaite/QuickTranslateOverlay/issues/new)，附上系统版本、出错的应用和复现步骤。请先遮住截图中的密钥和敏感文字。
