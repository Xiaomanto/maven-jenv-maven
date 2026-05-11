# mvnenv

`mvnenv` is a lightweight Maven version manager inspired by `jenv`.

It lets you:
- register multiple Maven installations,
- auto-download and install a specific Maven version,
- switch version globally / per-project / per-shell,
- route `mvn` calls through shims.

## Features

- `global`, `local`, `shell` version selection (priority: shell > local > global > system)
- `.maven-version` per-project file
- `mvn` and `mvnDebug` shims
- `install` command to download Maven archives and auto-register versions
- `doctor` command for setup checks

## Install

From this directory, run:

```bash
./install.sh
```

This one command will:
- install `mvnenv` to `$HOME/.local/bin/mvnenv` (or your custom target dir),
- update your shell rc file automatically (`~/.zshrc` / `~/.bashrc` / `~/.profile`),
- enable `mvnenv init`,
- add `alias mvn='mvnenv exec mvn'`,
- run `mvnenv rehash`.

Then apply it in current shell:

```bash
source ~/.zshrc
```

## Quick Start

Add Maven installations:

```bash
mvnenv add /opt/apache-maven-3.8.8
mvnenv add /opt/apache-maven-3.9.9
```

Or auto-install a version from Apache archive:

```bash
mvnenv install 3.9.15
```

List versions:

```bash
mvnenv versions
```

Set default globally:

```bash
mvnenv global 3.9.9
```

Set per-project version:

```bash
cd your-project
mvnenv local 3.8.8
```

Temporary shell override:

```bash
mvnenv shell 3.9.9
```

Inspect current version:

```bash
mvnenv current
mvnenv which mvn
```

Run Maven through resolved version:

```bash
mvn -v
# or
mvnenv exec mvn -v
```

## Commands

```text
mvnenv init -
mvnenv add [--name N] <maven-home>
mvnenv install [--url URL] [--name N] [--force] <version>
mvnenv remove <version>
mvnenv versions
mvnenv global <version|--unset>
mvnenv local <version|--unset>
mvnenv shell <version|--unset>
mvnenv current
mvnenv which [command]
mvnenv exec <command> [args...]
mvnenv rehash
mvnenv doctor
```

## Notes

- By default, `mvnenv` manages existing Maven installations, and `mvnenv install <version>` provides an optional automated download/install path.
- `mvnenv install <version>` downloads `apache-maven-<version>-bin.tar.gz` from Apache archive by default and registers it automatically.
- For `local` mode, commit `.maven-version` to your repository to share version pinning.
- If `mvnenv shell ...` does not persist in your terminal, ensure `eval "$(mvnenv init -)"` is loaded.

## License

This project is licensed under MIT. See [`LICENSE.txt`](./LICENSE.txt).

## Publish To Homebrew Tap

Automated publishing script:

```bash
scripts/publish_homebrew_tap.sh --owner <github-user> --version <x.y.z>
```

What it does:
- downloads your source archive from `https://github.com/<owner>/<repo>/archive/refs/tags/v<x.y.z>.tar.gz`,
- computes `sha256`,
- generates `Formula/mvnenv.rb`,
- creates (if needed) and pushes to `https://github.com/<owner>/homebrew-mvnenv`.

Requirements:
- source repo/tag already exists on GitHub
- `gh auth login` completed locally
- `git`, `curl`, `shasum` available
