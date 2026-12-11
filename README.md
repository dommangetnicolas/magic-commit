# Magic Commit

[![CI](https://github.com/dommangetnicolas/magic-commit/actions/workflows/ci.yml/badge.svg)](https://github.com/dommangetnicolas/magic-commit/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/dommangetnicolas/magic-commit)](https://github.com/dommangetnicolas/magic-commit/releases/latest)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![Website](https://img.shields.io/badge/website-magic--commit.nicolas--dmg.fr-6d4aff)](https://magic-commit.nicolas-dmg.fr/)

A macOS menu bar app that keeps an eye on your git projects and commits them with AI-written messages, in one click. Messages come from your local [Claude Code](https://claude.com/claude-code) CLI (`claude`), your local [OpenCode](https://opencode.ai) CLI (`opencode`), or from [opencommit](https://github.com/di-sukharev/opencommit) (`oco`): pick one from the ✨ menu at the bottom of the panel.

Commit as often as you like with a quick `WIP`, then let Magic Commit turn every WIP commit into a real, descriptive message before you push.

**Website:** [magic-commit.nicolas-dmg.fr](https://magic-commit.nicolas-dmg.fr/)

## Features

Each project in the panel shows its branch, changed files, WIP commits and ahead/behind counts, plus the actions that make sense right now:

- **Commit**: stages everything (unless you've already staged something) and commits with a generated message.
- **WIP**: makes an instant commit with the message `WIP`, with no AI call.
- **Batch oco**: gives each unpushed WIP commit a real message generated from that commit's own diff. Other commits keep their messages, empty WIP commits are dropped, and original author dates are kept.
- **Push**: runs `git push` (or `git push -u <remote> <branch>` for a new branch). It warns you first if WIP commits are still in there.

**Worktrees** are picked up automatically: every linked worktree of a project you've added shows under it, labelled with its branch, with the same buttons. Worktrees appear and disappear as you create and remove them, and clean ones fold behind a "clean worktrees" toggle. Adding a worktree's folder adds its repository instead. A clean worktree can be removed from its `…` menu; its branch is kept.

Projects are sorted by **most recent** activity by default: the newest of the last commit and the latest uncommitted change, across all of a project's worktrees. Switch to sorting by **name** with the ⇅ button at the top of the panel; your choice is remembered. The order is updated when the panel opens and holds while it's open, so rows don't move under your cursor.

The menu bar icon shows how many checkouts (projects and worktrees) have something to commit or push. Statuses refresh when you open the panel, every 60 seconds, and after your Mac wakes.

## Requirements

- macOS 14 Sonoma or later
- One message generator:
  - **Claude Code**: the [`claude` CLI](https://claude.com/claude-code), signed in once by running `claude` in a terminal. Magic Commit sends the staged diff and your recent commit subjects to `claude -p` (Haiku by default, with no tools enabled) and commits the reply, matching your repository's commit style. To use another model:

    ```bash
    defaults write io.github.dommangetnicolas.MagicCommit claudeModel sonnet
    ```

  - **OpenCode**: the [`opencode` CLI](https://opencode.ai), with a provider connected once by running `opencode auth login` in a terminal. Magic Commit sends the same input to `opencode run` (your OpenCode default model, in an archived session; permission requests are rejected) and commits the final reply. To pick a model (`provider/model`):

    ```bash
    defaults write io.github.dommangetnicolas.MagicCommit opencodeModel anthropic/claude-haiku-4-5
    ```

  - **opencommit**: installed and configured:

    ```bash
    npm install -g opencommit
    oco config set OCO_API_KEY=<your key>
    ```

  Magic Commit reads your `PATH` from your login shell, so tools installed through nvm, Homebrew or similar are found.

## Installation

### Download

1. Download `MagicCommit.zip` from the [latest release](https://github.com/dommangetnicolas/magic-commit/releases/latest) and unzip it.
2. Move **Magic Commit.app** to `/Applications`.
3. The app isn't notarized by Apple, so macOS blocks the first launch. Either right-click the app and choose **Open**, or run:

   ```bash
   xattr -dr com.apple.quarantine "/Applications/Magic Commit.app"
   ```

### Build from source

Requires Xcode 15.3+ (or a Swift 5.10+ toolchain).

```bash
git clone https://github.com/dommangetnicolas/magic-commit.git
cd magic-commit
./scripts/build-app.sh --install
```

Run `./scripts/build-app.sh --help` for all options.

## Usage

1. Click the wand icon in the menu bar, then **+** to add one or more git repositories.
2. Use the buttons on each project row to commit, WIP, batch-rename or push.
3. Use the `…` menu (or right-click a row) to open the project in Finder or Terminal, refresh it, or remove it.
4. Turn on **Launch at login** in the panel's footer to keep it running.

### Command line

Batch oco can also run without the UI:

```bash
"/Applications/Magic Commit.app/Contents/MacOS/MagicCommit" batch-oco ~/path/to/repo --generator claude
```

`--generator` is `claude`, `opencode` or `oco`; without it, the generator picked in the menu is used.

## How Batch oco works

Rewriting history is risky, so Batch oco is careful:

1. It takes the commits from the oldest unpushed WIP commit up to `HEAD` and replays them in a temporary `git worktree`.
2. Each WIP commit is re-staged there and the generator (`claude`, `opencode` or `oco`) writes its message. Other commits are re-committed unchanged.
3. The branch is moved to the rewritten history only if the final content is identical and `HEAD` hasn't moved in the meantime.

Your working tree and staged changes are never touched. If the generator fails partway through, nothing changes. Commits that are already pushed are never rewritten, and merge commits stop the operation.

## Contributing

Contributions are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) to get set up, and the [changelog](CHANGELOG.md) for what's new.

## License

[MIT](LICENSE)
