#!/usr/bin/env bash
# cc-notify 管理脚本
# 用法：./install.sh [install|uninstall|list-sounds|play-sound|set-sound|help]
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HS_DIR="$HOME/.hammerspoon"
HS_INIT="$HS_DIR/init.lua"
HS_MODULE="$HS_DIR/cc-notify.lua"
CLAUDE_DIR="$HOME/.claude"
CLAUDE_SETTINGS="$CLAUDE_DIR/settings.json"
CODEX_DIR="$HOME/.codex"
CODEX_HOOKS="$CODEX_DIR/hooks.json"
CODEX_NOTIFY_DIR="$CODEX_DIR/cc-notify"
CODEX_NOTIFY_SCRIPT="$CODEX_NOTIFY_DIR/cc-notify-codex-hook.py"

usage() {
  cat <<'EOF'
cc-notify

用法：
  ./install.sh install <target>         安装/更新指定目标：claude / codex / all
  ./install.sh uninstall <target>       卸载指定目标：claude / codex / all
  ./install.sh list-sounds              列出可用 macOS 系统音效
  ./install.sh play-sound <name>        播放某个音效，例如 Glass / Hero / Ping
  ./install.sh set-sound <kind> <name>  设置音效，kind 可为 done / wait / error
  ./install.sh help                     显示帮助

兼容简写：
  sounds                                等同 list-sounds
  play <name>                           等同 play-sound <name>
  sound <kind> <name>                   等同 set-sound <kind> <name>
EOF
}

require_target() {
  local target="${1:-}"
  if [ -z "$target" ]; then
    echo "✗ 请指定目标：claude / codex / all"
    echo "  例如：./install.sh install codex"
    exit 1
  fi
  if [ "$target" != "claude" ] && [ "$target" != "codex" ] && [ "$target" != "all" ]; then
    echo "✗ 无效目标：$target"
    echo "  可选目标：claude / codex / all"
    exit 1
  fi
}

timestamp() {
  date +%Y%m%d-%H%M%S
}

backup_file() {
  local file="$1"
  if [ ! -f "$file" ]; then
    return 0
  fi
  local dir
  local base
  dir="$(dirname "$file")"
  base="$(basename "$file")"
  mkdir -p "$dir/cc-notify-backups"
  cp "$file" "$dir/cc-notify-backups/$base.$(timestamp).bak"
  echo "    已备份 $file -> $dir/cc-notify-backups/"
}

backup_if_changed() {
  local src="$1"
  local dst="$2"
  if [ -f "$dst" ] && ! cmp -s "$src" "$dst"; then
    backup_file "$dst"
  fi
}

check_hammerspoon() {
  echo "==> 检查 Hammerspoon"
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
}

deploy_hammerspoon() {
  echo "==> 部署 Hammerspoon 模块"
  mkdir -p "$HS_DIR"
  backup_if_changed "$SCRIPT_DIR/cc-notify.lua" "$HS_MODULE"
  cp "$SCRIPT_DIR/cc-notify.lua" "$HS_MODULE"

  touch "$HS_INIT"
  if grep -q 'require("cc-notify")' "$HS_INIT" 2>/dev/null; then
    echo "    ✓ init.lua 已引用，跳过"
    return 0
  fi

  backup_file "$HS_INIT"
  {
    echo ''
    echo '-- >>> cc-notify install'
    echo '-- 自动加载 AI 提醒模块（cc-notify 安装脚本写入）'
    echo 'require("cc-notify")'
    echo '-- 编辑 ~/.hammerspoon/cc-notify.lua 后保存即可自动重载'
    echo 'hs.pathwatcher.new(os.getenv("HOME") .. "/.hammerspoon/", function(files)'
    echo '  for _, f in ipairs(files) do if f:match("%.lua$") then hs.reload(); return end end'
    echo 'end):start()'
    echo '-- <<< cc-notify install'
  } >> "$HS_INIT"
  echo "    ✓ 已写入 init.lua（含自动重载）"
}

deploy_codex_script() {
  echo "==> 部署 Codex hook 脚本"
  mkdir -p "$CODEX_NOTIFY_DIR"
  backup_if_changed "$SCRIPT_DIR/cc-notify-codex-hook.py" "$CODEX_NOTIFY_SCRIPT"
  cp "$SCRIPT_DIR/cc-notify-codex-hook.py" "$CODEX_NOTIFY_SCRIPT"
  chmod +x "$CODEX_NOTIFY_SCRIPT"
  echo "    ✓ 已写入 $CODEX_NOTIFY_SCRIPT"
}

merge_claude_hooks() {
  echo "==> 合并 Claude hooks"
  mkdir -p "$CLAUDE_DIR"
  backup_file "$CLAUDE_SETTINGS"
  python3 - "$CLAUDE_SETTINGS" "$SCRIPT_DIR/settings-hooks.json" <<'PY'
import json
import os
import sys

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
}

merge_codex_hooks() {
  echo "==> 合并 Codex hooks"
  mkdir -p "$CODEX_DIR"
  backup_file "$CODEX_HOOKS"
  python3 - "$CODEX_HOOKS" "$SCRIPT_DIR/codex-hooks.json" "$CODEX_NOTIFY_SCRIPT" <<'PY'
import json
import os
import sys

hooks_path, add_path, script_path = sys.argv[1:]
settings = {"hooks": {}}
if os.path.exists(hooks_path) and os.path.getsize(hooks_path) > 0:
    with open(hooks_path) as f:
        settings = json.load(f)
with open(add_path) as f:
    add = json.load(f)["hooks"]

script_commands = {
    "python3 ~/.codex/cc-notify/cc-notify-codex-hook.py post-tool-use":
        f"python3 {script_path} post-tool-use",
    "python3 ~/.codex/cc-notify/cc-notify-codex-hook.py stop":
        f"python3 {script_path} stop",
    "python3 ~/.codex/cc-notify/cc-notify-codex-hook.py clear":
        f"python3 {script_path} clear",
}
for groups in add.values():
    for group in groups:
        for hook in group.get("hooks", []):
            command = hook.get("command")
            if command in script_commands:
                hook["command"] = script_commands[command]

hooks = settings.setdefault("hooks", {})
for event, groups in add.items():
    existing = hooks.setdefault(event, [])
    have = {json.dumps(g, sort_keys=True) for g in existing}
    for g in groups:
        cmds = {h.get("command") for h in g.get("hooks", [])}
        dup = any(cmds & {h.get("command") for h in eg.get("hooks", [])}
                  for eg in existing)
        if not dup and json.dumps(g, sort_keys=True) not in have:
            existing.append(g)

with open(hooks_path, "w") as f:
    json.dump(settings, f, indent=2, ensure_ascii=False)
    f.write("\n")
print("    ✓ 已写入", hooks_path)
PY
}

install_cc_notify() {
  local target="$1"
  check_hammerspoon
  deploy_hammerspoon

  if [ "$target" = "claude" ] || [ "$target" = "all" ]; then
    merge_claude_hooks
  fi
  if [ "$target" = "codex" ] || [ "$target" = "all" ]; then
    deploy_codex_script
    merge_codex_hooks
  fi

  open -ga Hammerspoon || true
  echo ""
  echo "✅ 安装完成：$target"
  echo "   若是首次安装，请在系统设置授予 Hammerspoon「辅助功能」权限。"
  echo "   点击菜单栏 Hammerspoon 图标 → Reload Config（或保存任意 lua 文件触发自动重载）。"
  echo ""
  echo "   自测："
  echo "     open -g 'hammerspoon://cc-notify-codex-wait'    # 黄色提醒"
  echo "     open -g 'hammerspoon://cc-notify-codex-done'    # 绿色提醒"
  echo "     open -g 'hammerspoon://cc-notify-codex-error'   # 红色提醒"
  echo "     open -g 'hammerspoon://cc-notify-clear'         # 清除提醒"
}

remove_matching_hooks() {
  local file="$1"
  local mode="$2"
  if [ ! -f "$file" ]; then
    echo "    跳过，不存在：$file"
    return 0
  fi
  backup_file "$file"
  python3 - "$file" "$mode" <<'PY'
import json
import sys

path, mode = sys.argv[1], sys.argv[2]
with open(path) as f:
    data = json.load(f)

def should_remove(command):
    command = command or ""
    if mode == "claude":
        return "hammerspoon://cc-notify-claude-done" in command or \
            "hammerspoon://cc-notify-claude-wait" in command or \
            "hammerspoon://cc-notify-claude-clear" in command
    return "hammerspoon://cc-notify-" in command or \
        "/cc-notify/cc-notify-codex-hook.py" in command or \
        "~/.codex/cc-notify/cc-notify-codex-hook.py" in command

hooks = data.get("hooks", {})
for event in list(hooks.keys()):
    new_groups = []
    for group in hooks[event]:
        kept = [h for h in group.get("hooks", []) if not should_remove(h.get("command"))]
        if kept:
            group = dict(group)
            group["hooks"] = kept
            new_groups.append(group)
    if new_groups:
        hooks[event] = new_groups
    else:
        hooks.pop(event, None)

with open(path, "w") as f:
    json.dump(data, f, indent=2, ensure_ascii=False)
    f.write("\n")
print("    ✓ 已移除 cc-notify hooks:", path)
PY
}

remove_hammerspoon_loader() {
  if [ ! -f "$HS_INIT" ]; then
    return 0
  fi
  backup_file "$HS_INIT"
  python3 - "$HS_INIT" <<'PY'
import re
import sys

path = sys.argv[1]
with open(path) as f:
    text = f.read()

text = re.sub(r"\n?-- >>> cc-notify install\n.*?-- <<< cc-notify install\n?", "\n", text, flags=re.S)
text = re.sub(
    r"\n?-- 自动加载 (?:AI|Claude) 提醒模块.*?\nrequire\(\"cc-notify\"\)\n"
    r"-- 编辑 ~/.hammerspoon/cc-notify.lua 后保存即可自动重载\n"
    r"hs\.pathwatcher\.new\(os\.getenv\(\"HOME\"\) \.\. \"/\.hammerspoon/\", function\(files\)\n"
    r"  for _, f in ipairs\(files\) do if f:match\(\"%\.lua\$\"\) then hs\.reload\(\); return end end\n"
    r"end\):start\(\)\n?",
    "\n",
    text,
    flags=re.S,
)
text = re.sub(r"\nrequire\(\"cc-notify\"\)\n?", "\n", text)
with open(path, "w") as f:
    f.write(text)
print("    ✓ 已清理 Hammerspoon init.lua 引用")
PY
}

uninstall_cc_notify() {
  local target="$1"
  echo "==> 卸载 cc-notify：$target"

  if [ "$target" = "claude" ] || [ "$target" = "all" ]; then
    remove_matching_hooks "$CLAUDE_SETTINGS" claude
  fi
  if [ "$target" = "codex" ] || [ "$target" = "all" ]; then
    remove_matching_hooks "$CODEX_HOOKS" codex
    rm -f "$CODEX_NOTIFY_SCRIPT"
    rm -f "$CODEX_NOTIFY_DIR/state.json"
    rmdir "$CODEX_NOTIFY_DIR" 2>/dev/null || true
  fi
  if [ "$target" = "all" ]; then
    rm -f "$HS_MODULE"
    remove_hammerspoon_loader
  fi

  open -g 'hammerspoon://cc-notify-clear' 2>/dev/null || true
  echo "    ✓ 卸载完成，备份保存在对应目录的 cc-notify-backups/"
}

sound_files() {
  local dirs=()
  local dir
  for dir in /System/Library/Sounds /Library/Sounds "$HOME/Library/Sounds"; do
    if [ -d "$dir" ]; then
      dirs+=("$dir")
    fi
  done
  if [ "${#dirs[@]}" -eq 0 ]; then
    return 0
  fi
  find "${dirs[@]}" -type f \( -name '*.aiff' -o -name '*.caf' -o -name '*.wav' -o -name '*.mp3' \)
}

list_sounds() {
  sound_files | sed -E 's#.*/##; s#\.[^.]+$##' | sort -u
}

find_sound_file() {
  local name="$1"
  sound_files | awk -v wanted="$name" '
    BEGIN { found = "" }
    {
      base = $0
      sub(/^.*\//, "", base)
      sub(/\.[^.]+$/, "", base)
      if (base == wanted && found == "") found = $0
    }
    END { if (found != "") print found }
  '
}

play_sound() {
  local name="${1:-}"
  if [ -z "$name" ]; then
    echo "用法：./install.sh play-sound <name>"
    exit 1
  fi
  local file
  file="$(find_sound_file "$name")"
  if [ -z "$file" ]; then
    echo "✗ 找不到音效：$name"
    echo "  可运行 ./install.sh list-sounds 查看支持列表。"
    exit 1
  fi
  afplay "$file"
}

set_sound() {
  local kind="${1:-}"
  local name="${2:-}"
  if [ -z "$kind" ] || [ -z "$name" ]; then
    echo "用法：./install.sh set-sound <done|wait|error> <name>"
    exit 1
  fi
  if [ "$kind" != "done" ] && [ "$kind" != "wait" ] && [ "$kind" != "error" ]; then
    echo "✗ kind 必须是 done / wait / error"
    exit 1
  fi
  if [ -z "$(find_sound_file "$name")" ]; then
    echo "✗ 找不到音效：$name"
    echo "  可运行 ./install.sh list-sounds 查看支持列表。"
    exit 1
  fi
  if printf '%s' "$name" | grep -q '["\\]'; then
    echo "✗ 音效名不能包含引号或反斜杠"
    exit 1
  fi

  local field
  case "$kind" in
    done) field="doneSound" ;;
    wait) field="waitSound" ;;
    error) field="errorSound" ;;
  esac

  backup_file "$HS_MODULE"
  python3 - "$field" "$name" "$SCRIPT_DIR/cc-notify.lua" "$HS_MODULE" <<'PY'
import os
import re
import sys

field, sound, *paths = sys.argv[1:]
pattern = re.compile(rf'({re.escape(field)}\s*=\s*)"[^"]*"')
for path in paths:
    if not os.path.exists(path):
        continue
    with open(path) as f:
        text = f.read()
    new_text, count = pattern.subn(rf'\1"{sound}"', text, count=1)
    if count:
        with open(path, "w") as f:
            f.write(new_text)
        print(f"    ✓ 已设置 {path}: {field} = {sound}")
PY
  echo "    保存后 Hammerspoon 会自动重载；也可以手动 Reload Config。"
}

cmd="${1:-help}"
case "$cmd" in
  install)
    shift || true
    require_target "${1:-}"
    install_cc_notify "$1"
    ;;
  uninstall)
    shift || true
    require_target "${1:-}"
    uninstall_cc_notify "$1"
    ;;
  list-sounds|sounds)
    list_sounds
    ;;
  play-sound|play)
    shift || true
    play_sound "$@"
    ;;
  set-sound|sound)
    shift || true
    set_sound "$@"
    ;;
  help|-h|--help)
    usage
    ;;
  *)
    echo "未知命令：$cmd"
    usage
    exit 1
    ;;
esac
