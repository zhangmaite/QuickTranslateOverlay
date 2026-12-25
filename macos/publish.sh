#!/bin/bash
# Publish only after the native Apple Silicon and Intel smoke tests pass.
set -euo pipefail
cd "$(dirname "$0")"
tag="v$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)"
mac=QuickTranslateOverlay_macOS_Universal.zip
win=QuickTranslateOverlay_DeepSeekV4.1Flash_Windows_x64_2026-12-02.zip
repo="repos/$GITHUB_REPOSITORY"
release_id() {
    gh api "$repo/releases?per_page=100" --jq ".[] | select(.tag_name == \"$tag\") | .id"
}
id=$(release_id)
if [[ -n "$id" && "$(gh api "$repo/releases/$id" --jq .draft)" != true ]]; then
    echo "$tag already published. Bump CFBundleShortVersionString to publish another version."
    exit 0
fi

gh release download v2026.12.02 --pattern "$win"
echo "c7c40b76e24f189251b1ea1ff0e3bd7593360ed6f62dbb1189a3fef619d04513  $win" | shasum -a 256 -c -
shasum -a 256 "$mac" "$win" > SHA256SUMS.txt
cat SHA256SUMS.txt
title="QuickTranslateOverlay $tag · macOS + Windows"
cat > notes.md <<'END'
## 新增 Mac 版 · DeepSeek V4.1 Flash

- **Mac**（macOS 13 及以上，Apple 芯片和 Intel 通用）下载 QuickTranslateOverlay_macOS_Universal.zip，解压后拖到“应用程序”，打开设置保存自己的 API Key 并授权辅助功能。选中文字后按 **Control + Option + Q**。支持登录时启动。
- Mac 版为临时签名，未经 Apple Developer ID 签名和公证。请核对来源和校验值，遇到开发者验证提示时参阅 [Apple 官方说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)。
- **Windows**（10/11 x64，需要 D 盘）下载文件名含 Windows 的 ZIP，解压运行“安装并设置API密钥.cmd”。快捷键为 **Ctrl + Alt + Q**。沿用 v2026.12.02 的原始 Windows 安装包。
- 两个平台均需使用自己的 [DeepSeek API Key](https://platform.deepseek.com/api_keys)。选区和可用的附近文字会发送给 DeepSeek，Mac 可关闭上下文。请避免翻译敏感内容。

下载下方对应系统的 ZIP，Source code 为源码。两个安装包的校验值见 SHA256SUMS.txt。
END
if [[ -z "$id" ]]; then
    gh release create "$tag" --draft --target "$GITHUB_SHA" --title "$title" --notes-file notes.md "$mac" "$win" SHA256SUMS.txt
    id=$(release_id)
else
    gh release upload "$tag" --clobber "$mac" "$win" SHA256SUMS.txt
fi
[[ "$id" =~ ^[0-9]+$ ]]
[[ "$(gh api "$repo/releases/$id" --jq '.assets | length')" == 3 ]]
for asset in "$mac" "$win" SHA256SUMS.txt; do
    digest=$(shasum -a 256 "$asset" | awk '{print $1}')
    remote=$(gh api "$repo/releases/$id" --jq ".assets[] | select(.name == \"$asset\") | .digest")
    [[ "$remote" == "sha256:$digest" ]] || { echo "Checksum mismatch for $asset"; exit 1; }
done
gh api --method PATCH "$repo/releases/$id" -F draft=false -f make_latest=true \
    -f target_commitish="$GITHUB_SHA" -f name="$title" -F body=@notes.md --jq .html_url
