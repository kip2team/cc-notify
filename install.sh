#!/usr/bin/env bash
# claude-notify 一键安装脚本
# 作用：部署 Hammerspoon 提醒模块 + 把 hooks 合并进 ~/.claude/settings.json
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HS_DIR="$HOME/.hammerspoon"
HS_INIT="$HS_DIR/init.lua"
CLAUDE_DIR="$HOME/.claude"
SETTINGS="$CLAUDE_DIR/settings.json"

echo "==> 1/4 检查 Hammerspoon"
if [ ! -d "/Applications/Hammerspoon.app" ]; then
  if command -v brew >/dev/null 2>&1; then
    echo "    未检测到 Hammerspoon，使用 Homebrew 安装..."
    brew install --cask hammerspoon
  else
    echo "    ✗ 未安装 Hammerspoon 且未找到 Homebrew。"
    echo "      请先手动安装：https://www.hammerspoon.org/  然后重新运行本脚本。"
    exit 1
  fi
else
  echo "    ✓ 已安装"
fi

echo "==> 2/4 部署 Lua 模块"
mkdir -p "$HS_DIR"
cp "$SCRIPT_DIR/claude-notify.lua" "$HS_DIR/claude-notify.lua"
touch "$HS_INIT"
if ! grep -q 'require("claude-notify")' "$HS_INIT" 2>/dev/null; then
  {
    echo ''
    echo '-- 自动加载 Claude 提醒模块（claude-notify 安装脚本写入）'
    echo 'require("claude-notify")'
    echo '-- 编辑 ~/.hammerspoon/claude-notify.lua 后保存即可自动重载'
    echo 'hs.pathwatcher.new(os.getenv("HOME") .. "/.hammerspoon/", function(files)'
    echo '  for _, f in ipairs(files) do if f:match("%.lua$") then hs.reload(); return end end'
    echo 'end):start()'
  } >> "$HS_INIT"
  echo "    ✓ 已写入 init.lua（含自动重载）"
else
  echo "    ✓ init.lua 已引用，跳过"
fi

echo "==> 3/4 合并 hooks 到 settings.json"
mkdir -p "$CLAUDE_DIR"
[ -f "$SETTINGS" ] && cp "$SETTINGS" "$SETTINGS.bak.$(date +%s)" && echo "    已备份原 settings.json"
python3 - "$SETTINGS" "$SCRIPT_DIR/settings-hooks.json" <<'PY'
import json, sys, os
settings_path, hooks_path = sys.argv[1], sys.argv[2]
settings = {}
if os.path.exists(settings_path) and os.path.getsize(settings_path) > 0:
    with open(settings_path) as f:
        settings = json.load(f)
with open(hooks_path) as f:
    add = json.load(f)["hooks"]

hooks = settings.setdefault("hooks", {})
for event, groups in add.items():
    existing = hooks.setdefault(event, [])
    have = {json.dumps(g, sort_keys=True) for g in existing}
    for g in groups:
        # 按命令字符串去重，避免重复安装
        cmds = {h.get("command") for h in g.get("hooks", [])}
        dup = any(cmds & {h.get("command") for h in eg.get("hooks", [])}
                  for eg in existing)
        if not dup and json.dumps(g, sort_keys=True) not in have:
            existing.append(g)

with open(settings_path, "w") as f:
    json.dump(settings, f, indent=2, ensure_ascii=False)
    f.write("\n")
print("    ✓ 已写入", settings_path)
PY

echo "==> 4/4 启动并重载 Hammerspoon"
open -ga Hammerspoon || true
echo ""
echo "✅ 安装完成。"
echo "   若是首次安装，请在系统设置授予 Hammerspoon「辅助功能」权限。"
echo "   点击菜单栏 Hammerspoon 图标 → Reload Config（或保存任意 lua 文件触发自动重载）。"
echo ""
echo "   自测："
echo "     open -g 'hammerspoon://claude-wait'   # 应出现黄色脉冲边框+提示音"
echo "     open -g 'hammerspoon://claude-done'    # 应清除边框并播放完成音"
