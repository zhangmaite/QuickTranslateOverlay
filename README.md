# QuickTranslateOverlay

一个轻量的 Windows 桌面划词翻译工具。

选中文本后按 **Ctrl + Alt + Q**，翻译结果会显示在屏幕右上角；点击翻译窗口以外的位置即可关闭。

## 功能

- 中文自动翻译成英文
- 其他语言自动翻译成中文
- 单独的英文单词会给出释义和音标
- 尽量结合所选文本附近的上下文翻译
- 后台运行，并支持开机自启
- 使用 DeepSeek V4.1 Flash（API 模型 ID 为 `deepseek-flash`）

## 下载

请前往 [Releases](https://github.com/zhangmaite/QuickTranslateOverlay/releases/latest) 下载最新的 ZIP 安装包。

当前版本：`v2026.12.02`

每个版本的 Release 都附有 `SHA256SUMS.txt`，可用来核对下载的 ZIP。解压后的 `文件校验值.txt` 用于核对 EXE。

## 安装

1. 从 Releases 下载并解压 ZIP。
2. 双击 `安装并设置API密钥.cmd`。
3. 按提示粘贴你自己的 DeepSeek API Key。
4. 安装完成后，程序会启动并设置为当前用户开机自启。
5. 在任意程序中选中文本，按 `Ctrl + Alt + Q` 翻译。

程序默认安装到：

```text
D:\QuickTranslateOverlay
```

## 获取 DeepSeek API Key

1. 打开 [DeepSeek 开放平台](https://platform.deepseek.com/) 并注册或登录。
2. 充值后，在 API Keys 页面创建自己的密钥。
3. 安装时粘贴该密钥。

请勿把 API Key 发给他人、提交到 GitHub，或写入公开截图。

## 隐私说明

为完成翻译，程序会把以下信息发送给 DeepSeek API：

- 你选中的文本
- 当前程序和窗口信息
- 最多约 5000 个字符的附近上下文（用于改善翻译准确度）

API Key 保存为当前 Windows 用户的环境变量 `DEEPSEEK_API_KEY`。分享包内不包含作者或其他用户的 API Key、个人配置和运行日志。

## 系统要求

- Windows 10/11 x64，需有 D: 盘
- 可访问 DeepSeek API 的网络
- 有可用余额的 DeepSeek API Key

## 卸载

1. 退出 QuickTranslateOverlay。
2. 删除开始菜单“启动”目录中的 QuickTranslateOverlay 快捷方式。
3. 删除 `D:\QuickTranslateOverlay`。
4. 如不再使用，可删除当前用户环境变量 `DEEPSEEK_API_KEY`。
