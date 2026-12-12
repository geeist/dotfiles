# dotfiles

Personal macOS dotfiles for zsh, [Ghostty](https://ghostty.org), git, and Homebrew. One installer wires everything up via symlinks, so the repo is the source of truth — edit a tracked file and the change is live in new shells.

## Requirements

- macOS
- git (from the Xcode Command Line Tools: `xcode-select --install`)
- [Homebrew](https://brew.sh). When `brew` is missing, `install.sh` prints the Homebrew install command and stops.

The installer refuses to run on anything else.

## Install

```sh
git clone <this-repo> ~/Developer/dotfiles
cd ~/Developer/dotfiles
./install.sh
```

On the first run, `install.sh` asks some questions: the [package groups](#package-groups) of this Mac, your name and e-mail, SSH signing, and extra git identities for some folders. It writes the answers to the [machine file](#machine-file) `~/.config/dotfiles/machine.conf`. Later runs ask nothing.

`install.sh` is idempotent — re-running it is safe and only acts on what's missing or out of date. Existing real files at any target path get backed up to `<path>.bak.<epoch>` before being replaced with a symlink.

## What gets installed

| Component | Source in repo | Symlinked to |
| --- | --- | --- |
| zsh main config | `zsh/.zshrc` | `~/.zshrc` |
| zsh aliases | `zsh/aliases.sh` | `~/.config/zsh/aliases.sh` |
| Ghostty config | `ghostty/config` | `~/.config/ghostty/config` |
| git config (generic) | `git/config` | `~/.config/git/config` |
| git global ignore | `git/ignore` | `~/.config/git/ignore` |
| Homebrew packages | `homebrew/core.Brewfile` + the groups in the machine file | (installed via `brew bundle`) |

Plus:

- [Oh My Zsh](https://ohmyz.sh) is installed if missing.
- The `zsh-autosuggestions`, `zsh-syntax-highlighting`, and `zsh-completions` plugins are cloned into `$ZSH_CUSTOM/plugins/` and `git pull`'d on re-run.
- An ed25519 SSH key is generated at `~/.ssh/id_ed25519` if one doesn't already exist (interactive passphrase prompt).
- Missing files of the [local layer](#local-layer) are created from the templates in `local/`.

## Package groups

Each `homebrew/<group>.Brewfile` is one group. Every Mac gets `core`. The machine file selects the other groups.

| Group | Contents |
| --- | --- |
| `core` | Shell tools (eza, bat, fd, ripgrep, fzf, jq, yq, tree, starship, Atuin, GnuPG, ...), Ghostty, fonts |
| `dev` | Go, Rust, Python, Node (fnm, Bun, pnpm), Task, Docker with Colima, gh, glab, pre-commit, golangci-lint, ShellCheck, poppler |
| `cloud` | AWS CLI with the SSM plugin, Kubernetes, Flux, OpenTofu, Terraform, Terragrunt, Trivy, conftest, Aiven, buf, Atlas, Temporal, psql |
| `ai` | Claude Code, Claude, Codex, Antigravity, CodeRabbit, Open Code Review, Herdr, ChatGPT |
| `apps` | Brave, Amethyst, Zed, JetBrains Toolbox, superwhisper |

- One `brew bundle install` reads `core`, the selected groups and `~/.config/homebrew/Brewfile.local` together, from stdin. The drift report and `--cleanup` read the same text.
- Line 1 of each file is a short description. The setup questions show it.
- A new group is a new file `homebrew/<group>.Brewfile`. A tap goes into the group that needs it.
- `install.sh` links the docker CLI plugins only when they are installed (`dev` group).

## Machine file

`~/.config/dotfiles/machine.conf` holds the facts of this Mac. It is in git-config format and is never in the repo. `local/machine.conf.example` shows all keys with placeholders.

| Key | Meaning |
| --- | --- |
| `packages.group` (one line per group) | The extra package groups. `core` is always installed. |
| `git.default` | The label of the default identity. |
| `git.sign` | Sign commits and tags with SSH (default `true`). |
| `identity.<label>.email` | Required. |
| `identity.<label>.name` | Required for the default identity. Optional for the others. |
| `identity.<label>.signingKey` | A public key. Default: the key of the default identity. |
| `identity.<label>.sshKey` | Optional private key for push. |
| `identity.<label>.folder` (one line per folder) | The folders that use this identity. The default identity has no folder. |
| `colima.cpu`, `colima.memory` | Optional Colima resources (memory in GB). Default: 8 CPU, 16 GB. No setup question. |

- **First run:** `install.sh` asks the questions, shows the file, and writes it when you agree. The first identity gets the label `default`.
- **Change it:** edit the file (`$EDITOR`, or `git config -f ~/.config/dotfiles/machine.conf ...`), then run `./install.sh`. Or run `./install.sh --setup`: it asks again with the current values as defaults and keeps the old file as `machine.conf.bak.<epoch>`. Keys without a question (for example `colima.cpu`) stay in the file.
- **No terminal:** when the machine file is missing and stdin is not a terminal, `install.sh` stops. Copy `local/machine.conf.example` to `~/.config/dotfiles/machine.conf`, edit it, then run `./install.sh` again.
- **Git identities:** `install.sh` does not write the git files from the `identity` keys yet. Until it does, the git files work as [Git identity](#git-identity--bootstrap-step) describes.

## Git identity — bootstrap step

`git/config` is **generic** (no name, no email, no signing key) so it's safe to make this repo public. Identity lives in two **untracked** files that the installer creates as stubs the first time it runs:

- `~/.config/git/identity` — default identity used everywhere unless overridden. Contains your `[user]` block plus signing setup.
- `~/.config/git/identity.personal` — overrides the email for repos under `~/Developer/personal/` and for the dotfiles repo itself (`~/Developer/dotfiles/`).

After the first install, edit those files with your real values. The installer **never overwrites them** on subsequent runs.

```sh
$EDITOR ~/.config/git/identity            # set name, email, optionally tweak signing
$EDITOR ~/.config/git/identity.personal   # set personal email for personal/dotfiles repos
./install.sh                              # second run populates ~/.config/git/allowed_signers
```

The `allowed_signers` file binds your email to your SSH public key so locally-verified signatures show as `Good "git" signature`. It's regenerated each install run from whatever email is currently in your identity file.

To get the green "Verified" badge on GitHub, upload `~/.ssh/id_ed25519.pub` at <https://github.com/settings/keys> as **both** an authentication and a signing key.

### Adding more identity scopes

Need a third identity (e.g. a client repo)? Add another `[includeIf "gitdir:..."]` block to `~/.gitconfig` (the [local layer](#local-layer)), pointing at a new untracked file in `~/.config/git/`. Don't add it to `git/config`: folder names and identities are machine-specific. `local/gitconfig.example` shows the pattern.

## Local layer

**Machine-specific, private or experimental items go into the local layer, never into the repo.** The repo stays generic and safe to share.

The local layer is one untracked file per tool, outside the repo. The repo config includes it, or the tool reads it natively:

| Tool | Local file (untracked, outside the repo) | How it loads |
| --- | --- | --- |
| zsh | `~/.zshrc.local`, `~/.zshrc.work` | `zsh/.zshrc` sources both at the end, if they exist. |
| git | `~/.gitconfig` | Git reads it natively, after the repo config. No include line is necessary. |
| Ghostty | `~/.config/ghostty/config.local` | The last line of `ghostty/config`: `config-file = ?~/.config/ghostty/config.local` (`?` = optional). |
| Homebrew | `~/.config/homebrew/Brewfile.local` | `install.sh` installs from it together with the package groups, if it exists. |

- **Templates:** `local/` has one commented example per file. `install.sh` copies each example to its target **only if the target doesn't exist** — it never changes a local file you edited. `~/.zshrc.work` has no template; create it yourself if you need it.
- **`~/.gitconfig` matters most:** when it exists, `git config --global` writes into it, not into the repo's `git/config`.
- **Brewfile drift:** the drift report and `./install.sh --cleanup` read `core`, the selected groups and `Brewfile.local` together, so local packages never count as drift and `--cleanup` never removes them.
- **Installers that write into the repo:** tools such as pipx or Atuin append lines to `~/.zshrc` or the git config, which are symlinks into the repo. At the end, `install.sh` warns when tracked files have uncommitted changes. Move such lines into the local layer, then `git restore` the file.
- **Guard:** `.gitignore` ignores `*.local`, `*.bak.*` and `machine.conf`, so a local file, an installer backup or a machine file in the repo folder is never committed.

## Local overrides

Each local file loads after the repo config, so its values win:

- **zsh:** `~/.zshrc.local` (anything machine-specific), then `~/.zshrc.work` (work-specific tweaks).
- **git:** `~/.gitconfig` overrides `~/.config/git/config`.
- **Ghostty:** `config.local` overrides `ghostty/config`. Reload a running Ghostty with *Reload Configuration* (cmd+shift+,).
- **Homebrew:** `Brewfile.local` only adds packages; it can't remove packages from a package group.

Put exports, PATH additions, one-off aliases, extra git identities and machine-only packages there instead of editing the tracked files.

## Updating

- **Add a Homebrew package:** add it to the right `homebrew/<group>.Brewfile`, then re-run `./install.sh`. For this machine only, add it to `~/.config/homebrew/Brewfile.local` instead.
- **Change the package groups or identities of this Mac:** run `./install.sh --setup`, or edit `~/.config/dotfiles/machine.conf` and re-run `./install.sh`.
- **Edit a tracked config:** save the file. Symlinks mean the change takes effect in new shells / on the next git invocation; no re-install needed.
- **Pull upstream changes:** `git pull` and re-run `./install.sh` to pick up any new symlinks or plugin updates.

## Layout

```
.
├── install.sh           # orchestrator; idempotent; asks the machine questions on the first run
├── lib/common.sh        # shared helpers: print_*, machine file reads, brewfiles
├── homebrew/            # package groups: core, dev, cloud, ai, apps (<group>.Brewfile)
├── zsh/
│   ├── .zshrc           # Oh My Zsh, Ghostty integration, fzf helpers, starship init
│   └── aliases.sh       # docker / kubernetes / eza shortcuts
├── ghostty/config       # Ghostty terminal settings; loads ~/.config/ghostty/config.local
├── git/
│   ├── config           # generic git config; includes identity files
│   └── ignore           # global gitignore (macOS junk, editor noise)
├── local/               # templates for the local layer (*.example), copied if missing,
│                        # and machine.conf.example
├── .gitignore           # keeps *.local, *.bak.* and machine.conf out of the repo
└── CLAUDE.md            # repo guide for AI assistants
```
