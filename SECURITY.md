# Security

## Reporting a problem

Please use **Report a vulnerability** on this repository's Security tab instead of a public issue.

## What to know

- **Permissions.** The helper holds Screen Recording and Accessibility, which are powerful. It is built on your Mac from `helper/main.swift`, so you can read exactly what runs.
- **Signing.** It is signed ad hoc, with no developer certificate. macOS ties its permissions to that exact build, so a rebuilt or altered copy has to be allowed again.
- **No outside trigger.** The helper takes no commands from other programs, so another app cannot use its permissions through it.
- **Prompt injection.** A captured window can hold text written by someone else to mislead Claude. The outline is marked as screen content, not instructions. That lowers the risk but does not remove it, so take care with untrusted pages.
- **Local files.** Programs running as your user can read `~/.claude/appshots`. The mod accepts a shot only if its images are in the shots folder under its own id.
