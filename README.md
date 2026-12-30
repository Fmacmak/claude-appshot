<img src="assets/logo.svg" width="112" alt="App Shot logo">

# App Shot for Claude Code

Show Claude Code the window you are looking at. Tap both Shift keys, and the frontmost Mac window is attached to your next message, inspired by [Appshots in Codex](https://developers.openai.com/codex/appshots).

**[Watch the 24-second trailer](https://github.com/Fmacmak/claude-appshot/releases/download/v0.2.0/appshot-trailer.mp4)** (MP4, with sound)

An app shot is more than a screenshot. It carries:

- **An image** of the window.
- **An outline of its interface**, read through macOS Accessibility: headings, text, links with their addresses, buttons, field values, on/off states, the focused element and any selected text. It can include content scrolled out of view.
- **Where it came from**: the app, its bundle identifier, the window title and, for a web page, its URL.

```text
App: "Google Chrome" (com.google.Chrome)
Window: "Example Domain - Google Chrome"
URL: "https://example.com/"

page "Example Domain" -> https://example.com/
  heading "Example Domain"
  This domain is for use in documentation examples.
  link "Learn more" -> https://iana.org/domains/example
```

*Illustrative and shortened.*

## Requirements

- macOS 13 or later
- Claude Code with support for mods (built and tested on 2.1.358)
- Apple's command line tools, to build the helper: `xcode-select --install`

## Install

At the prompt of a Claude Code terminal session:

```text
/plugin install appshot --marketplace Fmacmak/claude-appshot
```

Or from a shell:

```bash
claude plugin install appshot --marketplace Fmacmak/claude-appshot
```

In the desktop app, click **+** next to the prompt box, then **Plugins**, **Add marketplace** with `Fmacmak/claude-appshot`, then **Add plugin**.

### Set up once

1. Start a new session and run `/appshot`. It builds the menu bar helper from source on your Mac and opens it.
2. In **System Settings > Privacy & Security**, allow **App Shot** under:
   - **Screen & System Audio Recording**, for the image
   - **Accessibility**, for the outline and the hotkey
3. Quit App Shot from its menu bar icon, then run `/appshot` again.

## Use

1. Bring any window to the front.
2. Tap both Shift keys together and let go. You hear a short sound.
3. Claude comes to the front with the shot waiting above the prompt. Type your question and send it.

Take several shots to send them together. **Remove** drops one before it is sent.

| To | Do this |
| --- | --- |
| Choose the session that gets shots | Send a message in it, or run `/appshot` there |
| Change the hotkey | Menu bar icon > **Hotkey** (both Shift, Command or Option keys) |
| Capture without the hotkey | Menu bar icon > **Capture front window** |
| Rebuild the helper, such as after an update | `/appshot setup` |

A rebuild clears the helper's two permissions, so macOS asks for them again.

## Privacy

- Nothing is captured until you use the hotkey or the menu.
- Shots are stored in `~/.claude/appshots/shots`, readable by your user only. Those older than 7 days are deleted when the helper starts or takes a shot.
- When you send a message, the waiting shots go to Claude with it. The project has no server, analytics or network code of its own.
- Password fields are left out of the outline, but **the image shows whatever is on screen**.
- In supported browsers the outline covers the page, not your tabs. The image still shows the tab bar.
- Claude may read shot images without a permission prompt. No other file is covered.

[SECURITY.md](SECURITY.md) has the details.

## Troubleshooting

| Problem | Try |
| --- | --- |
| The hotkey does nothing | Check Accessibility for App Shot, then quit and reopen the helper |
| "Needs Screen Recording permission" in the menu | Allow it, then quit and reopen the helper |
| Permission is on but does not work | Run `/appshot setup`, then allow both again |
| The shot went to another session | Run `/appshot` in the one you want |
| "(image only)" | The app exposes no text, or Accessibility is off |
| ChatGPT also reacts | Both Command keys is its default hotkey; choose another here |

## Limits

- macOS only.
- The shot waits above the prompt box, not inside it: a mod cannot add attachments to the desktop app's box.
- Canvas-drawn apps, such as Google Docs, may expose little text.
- Long outlines stop at 40,000 characters.

## Uninstall

Quit App Shot from its menu, then:

```bash
claude plugin uninstall appshot
rm -r ~/.claude/appshots
tccutil reset ScreenCapture local.claude-code.appshot
tccutil reset Accessibility local.claude-code.appshot
```

This deletes your saved shots too.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) and [how it works](docs/how-it-works.md).

## License

[MIT](LICENSE). An independent project, not affiliated with or endorsed by Anthropic or OpenAI.
