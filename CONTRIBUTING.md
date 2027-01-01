# Contributing

Thank you for helping. Bug reports, translations and code are all welcome.

## Reporting a bug

Use the bug form. The two things that help most are the version from **Settings > About** and the output of Canto started in a terminal. Remove anything private before you post it.

## Code

1. Build with `cargo run --release` (see the [README](README.md#build-from-source)).
2. Read [ARCHITECTURE](docs/ARCHITECTURE.md) and, for the interface, [DESIGN](docs/DESIGN.md).
3. Before a pull request:

   ```bash
   cargo fmt --all
   cargo clippy --workspace --all-targets -- -D warnings
   cargo test --workspace
   ```

Building the interface for the first time takes a minute. With [sccache](https://github.com/mozilla/sccache) and `RUSTC_WRAPPER=sccache` a change in one QML file afterwards takes seconds.

Tests that talk to Apple are skipped by default: `cargo test -- --ignored` runs them.

Keep a pull request to one thing and say how you tested it. New logic needs a test, a change people can see needs a line in `CHANGELOG.md`.

Please do not propose features that save, convert or unlock protected streams. They will not be accepted.

## Translations

Texts are written in English in the code. To update the files after changing them:

```bash
lupdate crates/canto-app/qml -ts i18n/canto_tr.ts -source-language en -target-language tr -locations none -no-obsolete
```

For a new language, copy the command with its code, translate the file with Qt Linguist, and add the code to `build.rs`, `resources.qrc`, `canto_set_language` and the language setting.

## Releases

Maintainers: set the version in `Cargo.toml` and `packaging/linux/PKGBUILD`, write its section in `CHANGELOG.md`, push, wait until CI is green (the release reuses what it compiled), then push a tag `vX.Y.Z`. CI tests, packages for Linux and Windows, signs and publishes it.
