# Contributing

Issues and pull requests are welcome.

## Run it from source

```bash
git clone https://github.com/Fmacmak/claude-appshot
claude --plugin-dir ./claude-appshot
```

Then run `/appshot setup` to build the helper from your copy.

## Check a change

```bash
claude plugin validate .
claude plugin test .
xcrun swiftc -typecheck helper/main.swift
```

The tests cover the mod. The helper needs real windows and permissions, so test it by hand with a browser, a native app and an Electron app, and say in the pull request what you tried.

Changing `helper/main.swift` means a rebuild, and macOS asks for both permissions again.

Please leave real app shots out of issues and commits: they can show private information.
