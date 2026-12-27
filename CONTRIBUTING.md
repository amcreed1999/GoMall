# Contributing to GoMall

Thanks for taking an interest in GoMall. This is a free, open-source personal hobby project under the [MIT License](LICENSE). It is provided as-is with **no guaranteed support or SLAs**.

## Local development

### Core package tests

The metrics, coaching, and export logic lives in the pure-Swift `ConversationCoachCore` module. On a machine with a Swift 6 toolchain:

```bash
swift test
```

That uses the root `Package.swift` and does not require Tuist or Xcode.

### Full iOS / watchOS app

On macOS with Xcode 26+ and Tuist 4:

```bash
tuist install
tuist generate
```

Then open the generated workspace in Xcode. See the [README](README.md) for more detail.

## Pull requests and issues

- Keep PRs focused on one change.
- Prefer opening an issue first for larger ideas or design questions.
- Make sure `swift test` passes before you open a PR that touches the core package.

## Do not commit local signing secrets

Local Xcode signing overrides and Team IDs must **never** be committed. Keep personal signing config in ignored local files (for example `*.xcconfig.local` or `Config.local.xcconfig`). Do not check in `.env*` files, certificates, or provisioning profiles.
