# Contributing

欢迎提交 issue 和 pull request。这个项目的目标是保持安装简单、行为可预测，并尽量少改用户已有配置。

## 开发检查

提交前请至少运行：

```bash
python3 -m json.tool settings-hooks.json >/dev/null
python3 -m json.tool codex-hooks.json >/dev/null
python3 -m py_compile cc-notify-codex-hook.py
bash -n install.sh
git diff --check
```

如果本机安装了 Lua，也建议运行：

```bash
luac -p cc-notify.lua
```

## 设计原则

- 不覆盖用户已有 Claude/Codex hooks，只追加并按命令去重。
- 修改用户配置前必须备份。
- 单独安装/卸载 `claude` 或 `codex` 时不能影响另一个目标。
- Hammerspoon 边框必须点击穿透，避免挡住用户操作。
- 任何持续显示的提醒都必须有明确取消路径。
