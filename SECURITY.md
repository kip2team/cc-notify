# Security Policy

## Supported Versions

当前只维护 `main` 分支上的最新版本。

## Reporting a Vulnerability

如果你发现安全问题，请不要在公开 issue 中贴敏感细节。可以先开一个不含利用细节的 issue，说明影响范围和联系方式；维护者会跟进私下沟通。

## Local Configuration Safety

`cc-notify` 会修改本机的 Claude/Codex hook 配置和 Hammerspoon 配置。安装脚本遵循以下规则：

- 修改前备份已有配置到对应目录的 `cc-notify-backups/`。
- 合并 hooks 时保留用户已有 hooks。
- 卸载时只移除本项目插入的 hooks。
- 不收集、不上传、不写入 API key、token 或会话内容。
