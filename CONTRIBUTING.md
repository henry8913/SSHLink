# Contributing to SSHLink

Thanks for taking the time to contribute. SSHLink is a local-first SSH client
for iOS, Android, macOS, Windows and Linux, and it is built to stay small,
private and easy to audit.

By participating you agree to follow the [Code of Conduct](CODE_OF_CONDUCT.md).

## Ways to contribute

- **Bug reports** — open an issue with the bug template. Include the platform,
  app version, steps to reproduce and what you expected.
- **Feature requests** — open an issue and explain the problem before the
  solution. Small, focused proposals are easier to review.
- **Documentation** — fixes to the README, store copy, screenshots and comments
  are always welcome.
- **Translations** — the app UI is English for now; store listings and docs can
  be Italian or English.
- **Code** — bug fixes, tests, accessibility, performance and platform polish.

## Before you start

- For anything larger than a small fix, **open an issue first** so we can agree
  on the approach before you spend time on it.
- Keep pull requests focused: one problem, one PR.
- Do not include credentials, private keys, hostnames or screenshots with
  personal data.
- Security issues must **not** be reported in public issues. See
  [SECURITY.md](SECURITY.md).

## Development setup

Requirements: **Flutter 3.50+** and the toolchain for the platform you want to
run.

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d macos        # or: flutter run -d "iPhone 18 Pro"
```

The demo sandbox is available from the onboarding screen, so you can test the
terminal, key bar and quick commands without a server.

### Tests

- `flutter test` runs the offline suite (models, crypto, UI flows).
- `SSHLINK_NETWORK_TESTS=1 flutter test test/network_smoke_test.dart` runs the
  opt-in SSH/SFTP test against a public server.

Add a test when you change models, persistence, crypto or a user flow. Keep the
offline suite independent from the network.

### Code style

- Run `dart format .` before committing.
- Follow the existing structure: `lib/core/theme`, `lib/core/widgets`,
  `lib/data`, `lib/ssh`, `lib/screens`.
- Reuse the design tokens (`AppColors`, `AppTheme`, `TerminalPalette`) instead of
  hard-coded colours.
- Keep platform code behind the existing abstractions; do not fork the app per
  platform.
- Avoid new dependencies unless they are clearly needed; mention them in the
  issue/PR.

## Commits and sign-off

Write clear commit messages in the imperative mood, for example:

```
Fix key export dialog on iOS
Add OSC 11 colour reply for light palettes
```

This project uses the **Developer Certificate of Origin (DCO)**. Sign off every
commit:

```bash
git commit -s -m "Your message"
```

The sign-off certifies that you wrote the change or have the right to submit it
under the project license. There is no separate CLA.

## Pull requests

A good PR:

- explains **what** changed and **why**
- links the related issue
- includes tests when behaviour changes
- keeps the diff readable
- passes `flutter analyze` and `flutter test`
- updates the README or store copy when the user-facing behaviour changes

Use the pull request template and tick the checklist.

## License

By contributing you agree that your contribution is licensed under the
[MIT License](LICENSE), the same license as the project. The SSHLink name, logo
and icon remain project trademarks and are not granted by the license.
