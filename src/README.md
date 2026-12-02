# Quick Translate Overlay

Windows 桌面划词翻译工具：选中文字后按 `Ctrl+Alt+Q`。

- 其他语言翻译成简体中文，中文翻译成自然英语
- 单个英文单词额外给出 IPA 音标、词性和中文释义
- 检查漏译、原样回显和缺失音标；不合格结果会移除上下文重试一次，仍失败则提示，不无限重试
- URL、数字和明确的代码标识可原样保留；两次请求共用 40 秒超时，关闭窗口可取消
- 尝试读取当前窗口标题、进程和可访问文本作为上下文
- 结果显示在屏幕右上角，点击窗口外自动隐藏
- 托盘图标提供配置入口和退出按钮

安装目录：`D:\QuickTranslateOverlay`

配置文件：`D:\QuickTranslateOverlay\config\settings.json`

默认模型：DeepSeek V4.1 Flash（API 模型 ID：`deepseek-flash`）。启动时会自动迁移旧版 Flash 模型配置。

API key 从用户环境变量 `DEEPSEEK_API_KEY` 读取，不写入源码。
