# dotfiles

Personal macOS dotfiles for zsh, [Ghostty](https://ghostty.org), git, and Homebrew. One installer wires everything up via symlinks, so the repo is the source of truth — edit a tracked file and the change is live in new shells.

## Requirements

- macOS
- [Homebrew](https://brew.sh)

The installer refuses to run on anything else.

## Install

```sh
git clone <this-repo> ~/Developer/dotfiles
cd ~/Developer/dotfiles
./install.sh
```

`install.sh` is idempotent — re-running it is safe and only acts on what's missing or out of date. Existing real files at any target path get backed up to `<path>.bak.<epoch>` before being replaced with a symlink.

## What gets installed

| Component | Source in repo | Symlinked to |
| --- | --- | --- |
| zsh main config | `zsh/.zshrc` | `~/.zshrc` |
| zsh aliases | `zsh/aliases.sh` | `~/.config/zsh/aliases.sh` |
| Ghostty config | `ghostty/config` | `~/.config/ghostty/config` |
| git config (generic) | `git/config` | `~/.config/git/config` |
| git global ignore | `git/ignore` | `~/.config/git/ignore` |
| Homebrew packages | `homebrew/Brewfile` | (installed via `brew bundle`) |

Plus:

- [Oh My Zsh](https://ohmyz.sh) is installed if missing.
- The `zsh-autosuggestions`, `zsh-syntax-highlighting`, and `zsh-completions` plugins are cloned into `$ZSH_CUSTOM/plugins/` and `git pull`'d on re-run.
- An ed25519 SSH key is generated at `~/.ssh/id_ed25519` if one doesn't already exist (interactive passphrase prompt).
- Missing files of the [local layer](#local-layer) are created from the templates in `local/`.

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
| Homebrew | `~/.config/homebrew/Brewfile.local` | `install.sh` installs from it, after `homebrew/Brewfile`, if it exists. |

- **Templates:** `local/` has one commented example per file. `install.sh` copies each example to its target **only if the target doesn't exist** — it never changes a local file you edited. `~/.zshrc.work` has no template; create it yourself if you need it.
- **`~/.gitconfig` matters most:** when it exists, `git config --global` writes into it, not into the repo's `git/config`.
- **Brewfile drift:** the drift report and `./install.sh --cleanup` read `homebrew/Brewfile` and `Brewfile.local` together, so local packages never count as drift and `--cleanup` never removes them.
- **Installers that write into the repo:** tools such as pipx or Atuin append lines to `~/.zshrc` or the git config, which are symlinks into the repo. At the end, `install.sh` warns when tracked files have uncommitted changes. Move such lines into the local layer, then `git restore` the file.
- **Guard:** `.gitignore` ignores `*.local` and `*.bak.*`, so a local file or an installer backup in the repo folder is never committed.

## Local overrides

Each local file loads after the repo config, so its values win:

- **zsh:** `~/.zshrc.local` (anything machine-specific), then `~/.zshrc.work` (work-specific tweaks).
- **git:** `~/.gitconfig` overrides `~/.config/git/config`.
- **Ghostty:** `config.local` overrides `ghostty/config`. Reload a running Ghostty with *Reload Configuration* (cmd+shift+,).
- **Homebrew:** `Brewfile.local` only adds packages; it can't remove packages from `homebrew/Brewfile`.

Put exports, PATH additions, one-off aliases, extra git identities and machine-only packages there instead of editing the tracked files.

## Updating

- **Add a Homebrew package:** edit `homebrew/Brewfile`, then `brew bundle --file homebrew/Brewfile` (or just re-run `./install.sh`). For this machine only, add it to `~/.config/homebrew/Brewfile.local` instead.
- **Edit a tracked config:** save the file. Symlinks mean the change takes effect in new shells / on the next git invocation; no re-install needed.
- **Pull upstream changes:** `git pull` and re-run `./install.sh` to pick up any new symlinks or plugin updates.

## Layout

```
.
├── install.sh           # orchestrator; idempotent; uses link_file + print_* helpers
├── homebrew/Brewfile    # grouped: programming languages, tooling, apps, fonts
├── zsh/
│   ├── .zshrc           # Oh My Zsh, Ghostty integration, fzf helpers, starship init
│   └── aliases.sh       # docker / kubernetes / eza shortcuts
├── ghostty/config       # Ghostty terminal settings; loads ~/.config/ghostty/config.local
├── git/
│   ├── config           # generic git config; includes identity files
│   └── ignore           # global gitignore (macOS junk, editor noise)
├── local/               # templates for the local layer (*.example), copied if missing
├── .gitignore           # keeps *.local and *.bak.* out of the repo
└── CLAUDE.md            # repo guide for AI assistants
```
