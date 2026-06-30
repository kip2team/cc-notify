## Summary


## Verification

- [ ] `python3 -m json.tool settings-hooks.json >/dev/null`
- [ ] `python3 -m json.tool codex-hooks.json >/dev/null`
- [ ] `python3 -m py_compile cc-notify-codex-hook.py`
- [ ] `bash -n install.sh`
- [ ] `git diff --check`

## Notes
