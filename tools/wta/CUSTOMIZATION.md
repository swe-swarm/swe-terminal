# Runtime Customization

## Change ACP CLI

Edit `agentCliPath` in the Terminal settings file you are using.

Packaged SWETerminal:
- `%LOCALAPPDATA%\Packages\SWESwarm.SWETerminal_rjpbba99tt37e\LocalState\settings.json`

Portable/local SWETerminal:
- `%LOCALAPPDATA%\Programs\SWETerminal\settings\settings.json`

Example:

```json
"agentCliPath": "copilot --acp --stdio --model claude-haiku-4.5"
```

Restart Terminal after changing it.

## Change Spawned Delegate Agent CLI

Edit `delegateAgentCliPath` in the same Terminal settings file.

Example:

```json
"delegateAgentCliPath": "copilot --model claude-haiku-4.5"
```

This is used for spawned delegate tabs and panels, separately from `agentCliPath`.

## Change Runtime Prompt

Edit:
- `%LOCALAPPDATA%\SWETerminal\prompts\terminal-agent.md`

Reference copy:
- `%LOCALAPPDATA%\SWETerminal\prompts\terminal-agent.default.md`

WTA sends `terminal-agent.md` once on an ACP session's first prompt, including
when that prompt is auto-fix. Later prompts send only current runtime context,
per-turn instructions, and user input. Auto-fix turns add `auto-fix.md` as an
instruction overlay; they do not create a separate agent mode or cause the base
prompt to be resent.
