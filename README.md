# QuickTranslateOverlay

选中文字，按一次快捷键，译文就会出现在屏幕右上角。点击弹窗外即可关闭。

| 系统 | 下载 v2026.12.25 | 翻译选区 |
| --- | --- | --- |
| macOS 13 及以上（Apple 芯片和 Intel 通用） | [下载 Mac 版 ZIP](https://github.com/zhangmaite/QuickTranslateOverlay/releases/download/v2026.12.25/QuickTranslateOverlay_macOS_Universal.zip) | **Control + Option + Q**（⌃⌥Q） |
| Windows 10/11 x64（需要 D 盘） | [下载 Windows 版 ZIP](https://github.com/zhangmaite/QuickTranslateOverlay/releases/download/v2026.12.25/QuickTranslateOverlay_DeepSeekV4.1Flash_Windows_x64_2026-12-02.zip) | **Ctrl + Alt + Q** |

本次新增 Mac 版，Windows 包沿用 v2026.12.02。可在 [发布页](https://github.com/zhangmaite/QuickTranslateOverlay/releases/tag/v2026.12.25) 下载 `SHA256SUMS.txt` 核对文件。

- 中文译成英文，其他语言译成简体中文。单选英文单词会附上音标和释义。
- 尽量结合附近上下文确定词义。翻译时可重新选词并按快捷键，取消上次请求。
- 使用 DeepSeek V4.1 Flash（`deepseek-flash`）。需要网络和自己的 API Key。

## 划词翻译要花多少钱？

**按这次实际用量估算，1 元大约能发起 800 次 API 请求。** 如果每天查几十次，按每次翻译发起一次请求算，一个月大约只花一两元。

| 每天请求次数 | 每月费用估算（按 30 天） |
| ---: | ---: |
| 20 次 | 约 0.75 元 |
| 50 次 | 约 1.88 元 |
| 100 次 | 约 3.75 元 |

估算依据为一笔 DeepSeek 账单，56 次请求共使用 44,112 个 Token，花费 0.07 元，折合每 100 次约 0.13 元。

DeepSeek 按输入和输出的 Token 计费。选区越长、附带的上下文越多，费用通常越高。遇到自动重试时，一次翻译可能产生两次请求。实际费用还会随使用时段变化，详见 [DeepSeek 官方价格](https://api-docs.deepseek.com/zh-cn/quick_start/pricing/)。

## 准备密钥

登录 [DeepSeek 开放平台](https://platform.deepseek.com/)，充值并在 [API Keys](https://platform.deepseek.com/api_keys) 创建密钥。使用费用从自己的 DeepSeek 账户扣除。请勿向他人发送密钥或把它放在截图里。

## macOS 安装

1. 解压 Mac 版 ZIP，将 `QuickTranslateOverlay.app` 拖到“应用程序”再打开。图标会出现在屏幕顶部菜单栏。
2. 本版使用临时签名，未经 Apple Developer ID 签名和公证。若系统提示无法验证开发者，请先确认来源和校验值。确认可信后，按 [Apple 官方说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac) 在“系统设置 → 隐私与安全性”选择“仍要打开”。
3. 在首次打开的设置窗口粘贴 API Key，点“保存”。点“打开辅助功能设置”，允许 QuickTranslateOverlay 读取选区。可勾选“登录 Mac 时启动”。
4. 在其他应用中选中 `nectar`，按下并松开 **⌃⌥Q**。应看到音标和“花蜜”等释义。点击弹窗中的复制图标可复制译文。
5. 部分应用无法直接读取选区，程序会尝试模拟 **⌘C**，这会更新剪贴板。若仍然读不到，或不想授予辅助功能权限，可手动复制后点菜单栏的“翻译剪贴板”。

## Windows 安装

1. 解压 Windows 版 ZIP，双击 `安装并设置API密钥.cmd`。
2. 按提示粘贴自己的 API Key。程序默认安装到 `D:\QuickTranslateOverlay` 并设置当前用户开机自启。
3. 选中文字，按 **Ctrl + Alt + Q** 翻译。取词时会更新剪贴板。

## 隐私与卸载

程序会将待翻译内容发送给 DeepSeek，请避免选择敏感信息。下载包不附带个人密钥。

- **Mac** 的密钥保存在本机钥匙串。默认附上可读取的附近上下文（最多 1600 个字符），可在设置中关闭。手动翻译剪贴板时仅提交剪贴板文字。卸载前在设置中移除密钥，关闭登录启动，退出后删除应用并撤销辅助功能权限。
- **Windows** 的密钥保存在当前用户环境变量 `DEEPSEEK_API_KEY`。请求可带有当前程序、窗口信息和最多约 5000 个字符的上下文。卸载时退出程序，删除“启动”目录里的快捷方式及安装目录，按需删除环境变量。

## 在 Mac 上构建

安装 Xcode 并选择其命令行工具，在仓库根目录运行 `bash macos/build.sh`。脚本运行离线测试，编译 arm64 和 x86_64 两个架构，合并、签名并验证压缩包。可选参数 `--smoke-test` 会尝试注册快捷键并短暂打开弹窗，测试前请先退出正在运行的实例。
