# cc-notify

![cc-notify preview](docs/assets/hero.svg)

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
![Platform](https://img.shields.io/badge/platform-macOS-lightgrey.svg)
![Claude](https://img.shields.io/badge/Claude-hooks-D97757.svg)
![Codex](https://img.shields.io/badge/Codex-hooks-24292F.svg)

给 Claude 和 Codex 补上清晰的桌面任务提醒：任务完成、等待交互、工具错误，不再靠肉眼盯终端或窗口。

![cc-notify states](docs/assets/states.svg)

## 功能

- 任务完成：绿色全屏边框 + 系统通知 + 完成音效。
- 等待交互：黄色全屏边框 + 系统通知 + 提示音效。
- Codex 工具失败：红色全屏边框 + 系统通知 + 错误音效。
- 点击系统通知可取消本地提醒，也可手动执行 clear 命令。
- 支持按目标安装/卸载：`claude`、`codex`、`all`。
- 安装和卸载前自动备份已有 Claude/Codex/Hammerspoon 配置。
- 合并 hooks 时保留用户已有 hooks，并按命令去重。
- 支持列出、试听、设置 macOS 系统音效。

## Requirements

- macOS
- Hammerspoon
- Python 3
- Claude hooks 或 Codex hooks

首次使用 Hammerspoon 时，需要在 **System Settings → Privacy & Security → Accessibility** 中允许 Hammerspoon。

## Install

```bash
git clone https://github.com/kip2team/cc-notify.git
cd cc-notify
chmod +x install.sh
```

按目标安装：

```bash
./install.sh install codex   # 只安装 Codex hook
./install.sh install claude  # 只安装 Claude hook
./install.sh install all     # 同时安装 Claude + Codex hooks
```

直接运行 `./install.sh` 只显示帮助，不会修改配置。

安装脚本会：

1. 检查 Hammerspoon；如果本机有 Homebrew 且未安装 Hammerspoon，会尝试安装。
2. 部署 Hammerspoon 模块到 `~/.hammerspoon/cc-notify.lua`。
3. 按目标合并 hooks：
   - `claude`：只写 `~/.claude/settings.json`
   - `codex`：只写 `~/.codex/hooks.json`，并部署 `~/.codex/cc-notify/cc-notify-codex-hook.py`
   - `all`：同时写 Claude + Codex
4. 启动 Hammerspoon。

修改已有配置前会自动备份：

- `~/.claude/cc-notify-backups/settings.json.<timestamp>.bak`
- `~/.codex/cc-notify-backups/hooks.json.<timestamp>.bak`
- `~/.hammerspoon/cc-notify-backups/cc-notify.lua.<timestamp>.bak`
- `~/.hammerspoon/cc-notify-backups/init.lua.<timestamp>.bak`

## Usage

自测 Hammerspoon 显示和音效：

```bash
open -g 'hammerspoon://cc-notify-codex-wait'    # 黄色提醒
open -g 'hammerspoon://cc-notify-codex-done'    # 绿色提醒
open -g 'hammerspoon://cc-notify-codex-error'   # 红色提醒
open -g 'hammerspoon://cc-notify-clear'         # 清除提醒
```

音效管理：

```bash
./install.sh list-sounds
./install.sh play-sound Glass
./install.sh set-sound done Hero
./install.sh set-sound wait Sosumi
./install.sh set-sound error Funk
```

`set-sound` 会更新项目中的 `cc-notify.lua`，并在已安装时同步更新 `~/.hammerspoon/cc-notify.lua`。

## Commands

| Command | Description |
|---|---|
| `./install.sh install codex` | 安装 Codex hook 和 helper |
| `./install.sh install claude` | 安装 Claude hook |
| `./install.sh install all` | 安装 Claude + Codex hooks |
| `./install.sh uninstall codex` | 只移除 Codex hook 和 helper |
| `./install.sh uninstall claude` | 只移除 Claude hook |
| `./install.sh uninstall all` | 移除两边 hooks，并清理共享 Hammerspoon 模块 |
| `./install.sh list-sounds` | 列出可用系统音效 |
| `./install.sh play-sound Glass` | 试听音效 |
| `./install.sh set-sound done Hero` | 设置完成音效 |
| `./install.sh help` | 查看帮助 |

## How It Works

Claude 使用 `~/.claude/settings.json`，Codex 使用 `~/.codex/hooks.json`。两者的 hooks 都可在特定事件执行 shell 命令。`cc-notify` 用这些 hook 触发 Hammerspoon URL event，再由 Hammerspoon 绘制点击穿透的全屏边框、发送通知、播放系统音效。

| Claude event | Trigger | Action |
|---|---|---|
| `Stop` | Claude 完成一轮响应 | `hammerspoon://cc-notify-claude-done` |
| `Notification` | 需要权限确认 / 空闲等待 | `hammerspoon://cc-notify-claude-wait` |
| `UserPromptSubmit` | 你又发了新消息 | `hammerspoon://cc-notify-claude-clear` |

| Codex event | Trigger | Action |
|---|---|---|
| `PermissionRequest` | 需要用户审批 / 交互 | `hammerspoon://cc-notify-codex-wait` |
| `PostToolUse` | 工具调用结束，helper 检测失败 | `hammerspoon://cc-notify-codex-error` |
| `Stop` | Codex 结束一轮响应 | helper 判断显示绿色完成或保持红色错误 |
| `UserPromptSubmit` | 你又发了新消息 | 清除提醒和本轮错误状态 |

Codex 需要 `cc-notify-codex-hook.py`，因为 `PostToolUse` 不是专门的错误事件。helper 会读取 hook payload，只有发现 `exit_code != 0`、`is_error: true`、`status: failed/error/timeout` 等失败信号时才触发红色提醒，并避免红色错误被随后到来的 `Stop` 绿色提醒覆盖。

## Customize

编辑 `~/.hammerspoon/cc-notify.lua` 顶部 `CFG`，保存即自动重载：

| Option | Description |
|---|---|
| `colors.wait` / `colors.done` / `colors.error` | 等待/完成/错误的边框颜色 |
| `borderWidth` | 边框粗细 px |
| `pulsePeriod` | 呼吸动画周期 |
| `doneSound` / `waitSound` / `errorSound` | 系统音效名 |
| `waitSoundBeeps` / `errorSoundBeeps` | 等待/错误音效连响次数 |
| `doneAutoClearSec` | 完成绿色边框自动消失秒数 |
| `waitAutoClearSec` / `errorAutoClearSec` | 等待/错误边框自动消失秒数；`0` 表示直到点击通知/下一次交互 |

## Uninstall

```bash
./install.sh uninstall codex
./install.sh uninstall claude
./install.sh uninstall all
```

单独卸载 `codex` 或 `claude` 不会删除共享的 Hammerspoon 模块；只有 `uninstall all` 会删除 `~/.hammerspoon/cc-notify.lua` 并清理安装脚本写入的 Hammerspoon loader。

## Troubleshooting

- 没有边框/声音：确认 Hammerspoon 正在运行，并手动执行自测 URL。
- 没有声音：先运行 `./install.sh play-sound Glass`；如果仍听不到，检查 macOS 输出设备和音量。
- 边框挡住点击：模块默认使用 `canvasMouseEvents(false, false, false, false)` 点击穿透；如异常可把 Hammerspoon canvas level 调低。
- Claude hook 没触发：确认 `~/.claude/settings.json` 是合法 JSON，并重启 Claude。
- Codex hook 没触发：确认 `~/.codex/hooks.json` 是合法 JSON，并重启 Codex；如果 Codex 要求信任 hooks，按界面提示确认。

## Development

```bash
python3 -m json.tool settings-hooks.json >/dev/null
python3 -m json.tool codex-hooks.json >/dev/null
python3 -m py_compile cc-notify-codex-hook.py
bash -n install.sh
git diff --check
```

如果本机安装了 Lua：

```bash
luac -p cc-notify.lua
```

## License

MIT. See [LICENSE](LICENSE).
