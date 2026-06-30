# claude-notify · Claude 桌面端任务提醒

给 Claude Mac 客户端补上「明显的屏幕提醒」：

- **任务完成** → 系统通知横幅 + 完成提示音
- **等待你交互**（需确认/输入）→ 全屏**黄色脉冲边框** + 警示音 + 通知

## 原理

Claude 桌面端与 Claude Code CLI 共用 `~/.claude/settings.json`，其中的 **hooks** 可在特定事件执行任意 shell 命令。本方案用 hook 触发 Hammerspoon 画屏幕边框/播声音：

| Claude 事件 | 触发条件 | 动作 |
|---|---|---|
| `Stop` | Claude 完成一轮响应 | `hammerspoon://claude-done`：通知 + 完成音 + 清边框 |
| `Notification`（`permission_prompt`/`idle_prompt`/`elicitation_dialog`） | 需要权限确认 / 空闲等待 | `hammerspoon://claude-wait`：黄色脉冲边框 + 警示音 |
| `UserPromptSubmit` | 你又发了新消息 | `hammerspoon://claude-clear`：清除边框 |

为什么用 Hammerspoon：系统通知和声音 `osascript`/`afplay` 就能做，但「全屏黄色边框」需要一个常驻、置顶、点击穿透的覆盖窗口。Hammerspoon 是免费的 macOS 自动化工具，一次安装即可用 `hs.canvas` 精确画边框，比自己写原生 Swift App 快得多、改起来也灵活。

## 安装

```bash
cd claude-notify
chmod +x install.sh
./install.sh
```

脚本会：

1. 检查/用 Homebrew 安装 Hammerspoon
2. 把 `claude-notify.lua` 拷到 `~/.hammerspoon/`，并在 `init.lua` 写入加载与自动重载
3. 把 hooks 合并进 `~/.claude/settings.json`（自动备份、按命令去重）
4. 启动 Hammerspoon

首次安装需在 **系统设置 → 隐私与安全性 → 辅助功能** 勾选 Hammerspoon。

## 自测

```bash
open -g 'hammerspoon://claude-wait'    # 出现黄色脉冲边框 + 提示音
open -g 'hammerspoon://claude-done'     # 清除边框 + 完成音
```

之后回到 Claude 跑一个任务：完成时听到完成音、需要你点确认时屏幕四周变黄。

## 自定义

编辑 `~/.hammerspoon/claude-notify.lua` 顶部 `CFG`，保存即自动重载：

| 参数 | 说明 |
|---|---|
| `borderColor` | 边框颜色（默认黄） |
| `borderWidth` | 边框粗细 px（默认 10） |
| `pulsePeriod` | 呼吸周期秒（默认 0.8） |
| `doneSound` / `waitSound` | 系统音名（Glass / Sosumi / Funk / Ping / Hero…） |
| `waitSoundBeeps` | 等待时连响次数 |
| `autoClearSec` | >0 时边框 N 秒后自动消失；0=一直显示到下一次交互 |

## 卸载

1. 删除 `~/.hammerspoon/claude-notify.lua`，并移除 `init.lua` 里 `require("claude-notify")` 那几行
2. 从 `~/.claude/settings.json` 的 `hooks` 中删除三段 `hammerspoon://` 命令（或还原 `settings.json.bak.*` 备份）

## 排错

- **没有边框/声音**：确认 Hammerspoon 在运行且已 Reload Config；终端跑一遍上面的自测命令定位是 hook 问题还是 Hammerspoon 问题。
- **完成音不响**：`Stop` 每轮响应都会触发，属正常；如太频繁可在 settings.json 删掉 `Stop` 那段只保留等待提醒。
- **边框挡住点击**：模块已设 `canvasMouseEvents(false…)` 点击穿透；若异常，把 `claude-notify.lua` 里 level 调低为 `overlay` 再试。
- **hook 没触发**：确认 `~/.claude/settings.json` 是合法 JSON（`python3 -m json.tool ~/.claude/settings.json`），并重启 Claude 客户端。
