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

On the first run, `install.sh` asks some questions: the [package groups](#package-groups) of this Mac, your name and e-mail, SSH signing, extra git identities for some folders, and the [macOS settings](#macos-settings). It writes the answers to the [machine file](#machine-file) `~/.config/dotfiles/machine.conf`. Later runs ask nothing.

`install.sh` is idempotent — re-running it is safe and only acts on what's missing or out of date. Existing real files at any target path get backed up to `<path>.bak.<epoch>` before being replaced with a symlink. At the end, it runs [`./recon`](#check-this-mac-recon), which lists what is still different.

## Check this Mac: recon

```sh
./recon          # all 13 checks (about 8 seconds, because of brew)
./recon --quick  # without the two Homebrew checks (less than 1 second)
```

`recon` compares this Mac with the repo and the machine file. It only reads: it changes no file and installs nothing. For each difference, it prints one line with the area, the difference and a fix hint. The last line is a summary.

```
link    ~/.zshrc is a file, not a link to zsh/.zshrc       fix: ./install.sh
brew    extra: cask warp                                   fix: add to a Brewfile, or ./install.sh --cleanup
recon: 2 differences (13 checks)
```

When all is correct: `recon: in sync (13 checks)`.

| # | Area | What recon checks |
| --- | --- | --- |
| 1 | `machine` | The machine file exists and git can read it. `git.default` names an identity, the default identity has a name, each identity has an e-mail, and each package group has a Brewfile. |
| 2 | `link` | Each link of the table in [What gets installed](#what-gets-installed) points into the repo. The docker CLI plugins only when they are installed. |
| 3 | `local` | The files of the [local layer](#local-layer) exist. `~/.gitconfig` is the important one. |
| 4 | `git` | The [generated git files](#git-identities) are equal to the text from the machine file. |
| 5 | `git` | No generated `identity.<label>` file is left from an identity that you removed. |
| 6 | `git` | `~/.gitconfig` and `git/config` have no `user.*` key and no `includeIf` rule. |
| 7 | `key` | Each signing key and SSH key of the machine file exists. |
| 8 | `zsh` | Oh My Zsh and its three plugins exist. |
| 9 | `backup` | No `<path>.bak.<epoch>` backup from `install.sh` is next to a link. |
| 10 | `repo` | No tracked file of the repo has uncommitted changes (for example, lines that a tool installer added). |
| 11 | `brew` | Each package of the Brewfiles of this Mac is installed (`missing: ...`). |
| 12 | `brew` | Each installed package is in a Brewfile of this Mac (`extra: ...`). |
| 13 | `macos` | Only with `macos.defaults = true`: each setting of `macos/defaults.sh` has its value on this Mac. |

- **Exit codes:** 0 in sync, 1 differences, 2 usage error, 3 `recon` itself failed.
- **Skipped checks:** without a machine file, checks 4, 5, 7, 11, 12 and 13 do not run. Without Homebrew, checks 11 and 12 do not run. The summary line shows the number of skipped checks.
- **`install.sh` and recon:** `install.sh` returns 0 also when `recon` finds differences. Do the fixes, then run `./recon` again.
- **No values in the output:** the lines name files, keys and labels, but no e-mail address and no key.

## What gets installed

| Component | Source in repo | Symlinked to |
| --- | --- | --- |
| zsh main config | `zsh/.zshrc` | `~/.zshrc` |
| zsh aliases | `zsh/aliases.sh` | `~/.config/zsh/aliases.sh` |
| Ghostty config | `ghostty/config` | `~/.config/ghostty/config` |
| Zed settings | `zed/settings.json` | `~/.config/zed/settings.json` |
| Atuin config (only the changed keys) | `atuin/config.toml` | `~/.config/atuin/config.toml` |
| Starship prompt config | `starship/starship.toml` | `~/.config/starship.toml` |
| git config (generic) | `git/config` | `~/.config/git/config` |
| git global ignore | `git/ignore` | `~/.config/git/ignore` |
| Homebrew packages | `homebrew/core.Brewfile` + the groups in the machine file | (installed via `brew bundle`) |

Plus:

- [Oh My Zsh](https://ohmyz.sh) is installed if missing.
- The `zsh-autosuggestions`, `zsh-syntax-highlighting`, and `zsh-completions` plugins are cloned into `$ZSH_CUSTOM/plugins/` and `git pull`'d on re-run.
- The [git identity files](#git-identities) are generated from the machine file.
- An ed25519 SSH key pair is generated for each signing key and SSH key of the machine file that is missing (interactive passphrase prompt). The default is `~/.ssh/id_ed25519`.
- Missing files of the [local layer](#local-layer) are created from the templates in `local/`.
- `ls`, `la`, `ll`, `tree` and `lt` (in `zsh/aliases.sh`) use [eza](https://github.com/eza-community/eza) when stdin is a terminal, else the system `ls` and `tree`. eza reads file names from a stdin that is not a terminal, so in a script or an AI agent's shell it would wait forever.

## Package groups

Each `homebrew/<group>.Brewfile` is one group. Every Mac gets `core`. The machine file selects the other groups.

| Group | Contents |
| --- | --- |
| `core` | Shell tools (eza, bat, fd, ripgrep, fzf, jq, yq, tree, starship, Atuin, GnuPG, ...), Ghostty, fonts |
| `dev` | Go, Rust, Python, Node (fnm, Bun, pnpm), Task, Docker with Colima, gh, glab, pre-commit, golangci-lint, ShellCheck, poppler |
| `cloud` | AWS CLI with the SSM plugin, Kubernetes, Flux, OpenTofu, Terraform, Terragrunt, Trivy, conftest, Aiven, buf, Atlas, Temporal, psql |
| `ai` | Claude Code, Claude, Codex, Antigravity, CodeRabbit, Open Code Review, Herdr, ChatGPT |
| `apps` | Brave, Amethyst, Zed, JetBrains Toolbox, superwhisper |

- One `brew bundle install` reads `core`, the selected groups and `~/.config/homebrew/Brewfile.local` together, from stdin. `./recon` (checks 11 and 12) and `--cleanup` read the same text.
- Line 1 of each file is a short description. The setup questions show it.
- A new group is a new file `homebrew/<group>.Brewfile`. A tap goes into the group that needs it.
- Homebrew loads a formula from a third-party tap only when it is trusted. Put the trust on the `tap` line: `tap "oven-sh/bun", trusted: { formula: "bun" }`. `--cleanup` removes all trust that is not in the Brewfiles.
- `install.sh` links the docker CLI plugins only when they are installed (`dev` group).
- `install.sh` links the Zed settings also when Zed (`apps` group) is not installed. The link does no harm.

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
| `macos.defaults` | Apply the [macOS settings](#macos-settings) of `macos/defaults.sh`, and let `./recon` compare them (default `false`). |
| `colima.cpu`, `colima.memory` | Optional Colima resources (memory in GB). Default: 8 CPU, 16 GB. No setup question. |

- **First run:** `install.sh` asks the questions, shows the file, and writes it when you agree. The first identity gets the label `default`.
- **Change it:** edit the file (`$EDITOR`, or `git config -f ~/.config/dotfiles/machine.conf ...`), then run `./install.sh`. Or run `./install.sh --setup`: it asks again with the current values as defaults and keeps the old file as `machine.conf.bak.<epoch>`. Keys without a question (for example `colima.cpu`) stay in the file.
- **No terminal:** when the machine file is missing and stdin is not a terminal, `install.sh` stops. Copy `local/machine.conf.example` to `~/.config/dotfiles/machine.conf`, edit it, then run `./install.sh` again.
- **Git identities:** `install.sh` generates the git files from the `identity` keys. See [Git identities](#git-identities).

## macOS settings

`macos/defaults.sh` holds some macOS settings (Finder, Dock, keyboard, trackpad) as a list of `defaults` keys with their values. `install.sh` runs it only when the machine file has `macos.defaults = true`; `./install.sh --setup` asks for it.

- **Only differences:** the script writes a key only when its value on this Mac is different. Then it restarts Finder or the Dock, if one of their keys changed. Keyboard and trackpad keys apply to apps that start after the change, some only after the next login.
- **The values:** they are the values of the Mac where the list was made, so a run there changes nothing. A key that was not set there uses the macOS default and is not in the list.
- **Check:** `./recon` (check 13) compares the list with this Mac, with `defaults read` only. A line names the domain and the key, not the value.
- **Run it alone:** `macos/defaults.sh`. To change a setting, edit its line in the list.

## Git identities

`git/config` is **generic**: no name, no e-mail, no signing key, no folder. So the repo is safe to share. The identities are in the machine file. On each run, `install.sh` generates these **untracked** files from it:

| File | Content |
| --- | --- |
| `~/.config/git/identity` | The `[user]` block of the default identity and the SSH signing setup. Then one `includeIf "gitdir:<folder>"` rule for each folder of the other identities. `git/config` includes this file. |
| `~/.config/git/identity.<label>` | One file for each other identity: its `[user]` keys that are set, and `core.sshCommand` when the identity has an `sshKey`. |
| `~/.config/git/allowed_signers` | One line for each identity: its e-mail and its signing key. With it, local signature checks show `Good "git" signature`. |

- Line 1 of each file is `# Generated by install.sh from ~/.config/dotfiles/machine.conf. Do not edit.` Change the machine file, not these files.
- `install.sh` writes a file only when its text changed. When you remove an identity from the machine file, its old `identity.<label>` file stays. `./recon` reports it. Delete it yourself.
- **Keys:** when a signing key or an `sshKey` of the machine file is missing, `install.sh` generates it with `ssh-keygen` (it asks for a passphrase). Then it tells you to upload the new public key to your git host as an authentication key and as a signing key (GitHub: <https://github.com/settings/keys>). It never changes a key that exists.
- **Shared key:** when two identities have the same signing key, a local signature check shows the e-mail of the identity that comes first in the machine file. Git takes the first `allowed_signers` line with that key. The signature is good in both cases, and GitHub is not affected. To see the correct e-mail in each folder, give each identity its own `signingKey`.
- **No signing:** with `git.sign = false`, the files have no signing setup, and `allowed_signers` is not written.
- **Older setup:** on a Mac with hand-made identity files from an older version of this repo, the first run replaces them and prints a warning. Put their values into the machine file first.

### Add an identity for some folders

Add a section to the machine file, then run the git step. From the repo folder:

```sh
git config -f ~/.config/dotfiles/machine.conf identity.client.email you@client.example
git config -f ~/.config/dotfiles/machine.conf --add identity.client.folder '~/Developer/client/'
/bin/bash -c 'source ./install.sh; install_git_config; install_git_identities'
```

The last line runs only the git step: it needs no Homebrew and changes nothing else. A full `./install.sh` does the same step. `./install.sh --setup` asks for the identities again.

Do not put identities into `git/config` or `~/.gitconfig`: folder names and e-mail addresses are machine-specific, and git reads `~/.gitconfig` last, so a `[user]` key there wins in all folders.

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
- **Brewfile drift:** `./recon` and `./install.sh --cleanup` read `core`, the selected groups and `Brewfile.local` together, so local packages never count as drift and `--cleanup` never removes them.
- **Installers that write into the repo:** tools such as pipx or Atuin append lines to `~/.zshrc` or the git config, which are symlinks into the repo. `./recon` reports tracked files with uncommitted changes. Move such lines into the local layer, then `git restore` the file.
- **Guard:** `.gitignore` ignores `*.local`, `*.bak.*` and `machine.conf`, so a local file, an installer backup or a machine file in the repo folder is never committed.

## Local overrides

Each local file loads after the repo config, so its values win:

- **zsh:** `~/.zshrc.local` (anything machine-specific), then `~/.zshrc.work` (work-specific tweaks).
- **git:** `~/.gitconfig` overrides `~/.config/git/config`.
- **Ghostty:** `config.local` overrides `ghostty/config`. Reload a running Ghostty with *Reload Configuration* (cmd+shift+,).
- **Homebrew:** `Brewfile.local` only adds packages; it can't remove packages from a package group.

Put exports, PATH additions, one-off aliases and machine-only packages there instead of editing the tracked files. Git identities go into the [machine file](#machine-file).

## Updating

- **Add a Homebrew package:** add it to the right `homebrew/<group>.Brewfile`, then re-run `./install.sh`. For this machine only, add it to `~/.config/homebrew/Brewfile.local` instead.
- **Change the package groups, identities or macOS settings of this Mac:** run `./install.sh --setup`, or edit `~/.config/dotfiles/machine.conf` and re-run `./install.sh`.
- **Edit a tracked config:** save the file. Symlinks mean the change takes effect in new shells / on the next git invocation; no re-install needed.
- **Pull upstream changes:** `git pull` and re-run `./install.sh` to pick up any new symlinks or plugin updates.
- **See what is different:** `./recon`, or `./recon --quick` without the Homebrew checks.

## Layout

```
.
├── install.sh           # orchestrator; idempotent; asks the machine questions on the first run
├── recon                # read-only: compares this Mac with the repo and the machine file
├── lib/common.sh        # shared helpers: print_*, machine file reads, brewfiles, git file renders
├── homebrew/            # package groups: core, dev, cloud, ai, apps (<group>.Brewfile)
├── zsh/
│   ├── .zshrc           # Oh My Zsh, Ghostty integration, fzf helpers, starship init
│   └── aliases.sh       # docker / kubernetes shortcuts; ls, la, ll, tree, lt (eza on a terminal)
├── ghostty/config       # Ghostty terminal settings; loads ~/.config/ghostty/config.local
├── zed/settings.json    # Zed settings (the whole file: Zed has no include file)
├── atuin/config.toml    # Atuin: only the keys that are different from the defaults
├── starship/starship.toml # Starship: the default prompt with a longer command_timeout
├── macos/defaults.sh    # macOS settings (Finder, Dock, keyboard, trackpad); macos.defaults = true
├── git/
│   ├── config           # generic git config; includes ~/.config/git/identity
│   └── ignore           # global gitignore (macOS junk, editor noise)
├── local/               # templates for the local layer (*.example), copied if missing,
│                        # and machine.conf.example
├── .gitignore           # keeps *.local, *.bak.* and machine.conf out of the repo
└── CLAUDE.md            # repo guide for AI assistants
```
