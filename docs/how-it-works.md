# How it works

Two parts talk through files in `~/.claude/appshots`.

```text
both Shift keys
      |
App Shot.app (helper/main.swift)
      |  shots/<id>.png, shots/<id>.thumb.png
      |  inbox/<id>.json
      v
Claude Code mod (hooks/register.tsx)
      |  thumbnail above the prompt
      v
your next message
```

## The helper

A menu bar app in one Swift file.

- **Hotkey.** It listens to modifier key changes only. A tap counts when both keys go down and up within a second with no other key pressed in between. It checks that with the system's count of key presses, so it never sees which keys you type.
- **Image.** It finds the frontmost app's first normal window and runs `screencapture` on that window alone.
- **Outline.** It walks the window's Accessibility tree. Unnamed layout containers are dropped. The walk stops at 40,000 characters, 15,000 elements or a time limit, and the shot is then marked as cut short.
- **Browsers.** Chromium builds its page tree only when asked, so the helper asks, then reads until two reads agree, for up to 4 seconds. It reads the page and skips the tabs and toolbar.

It is a separate app, not a child of Claude Code, because macOS ties permissions to the program that asks. Claude Code's own path can change with an update.

## The mod

| Hook | What it does |
| --- | --- |
| `session.start` | Registers `/appshot`, opens the helper if it is built, checks the inbox every 0.7 seconds |
| `command.run` | Builds the helper when missing or on `/appshot setup`; points shots at this session |
| `prompt.submit` | Adds the waiting shots to your message as context, then clears them |
| `tool.check` | Allows `Read` on shot images only |
| `ui.render` | Draws the waiting shots above the prompt |

**Which session gets a shot.** Each message you send writes that session's id to `active`. Only that session collects from the inbox. Scheduled prompts and messages from other agents do not count.

**What Claude receives.** The outline goes in as text. The image goes in as a path, which Claude opens with its `Read` tool.
