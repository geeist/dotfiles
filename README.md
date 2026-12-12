# dotfiles

macOS dotfiles for zsh, [Rex](https://www.superlogical.com/rex), git and [Homebrew](https://brew.sh), with settings for Zed, Atuin, Starship and macOS. `./install.sh` sets up a Mac. `./recon` shows where a Mac differs from the repo.

The configs are links into the repo, so the repo is the source of truth: when you edit a tracked file, the change is live in the next shell. The facts of each Mac (git identities, package groups) are in a machine file outside the repo. So you can fork the repo, and nothing private goes into it.

## Quick start

You need:

- macOS.
- git, from the Xcode Command Line Tools: `xcode-select --install`.
- Homebrew. When `brew` is missing, `install.sh` asks its questions, prints the Homebrew install command and stops. Install Homebrew, then run `./install.sh` again.

Steps:

1. Clone the repo into the folder where it stays. The links point into this folder.

   ```sh
   git clone <repo-url> ~/Developer/dotfiles
   cd ~/Developer/dotfiles
   ./install.sh
   ```

2. Answer the questions of the first run:
   - the extra [package groups](#package-groups) (`core` is always installed),
   - your name and your default e-mail,
   - SSH signing of commits and tags, and the signing key (default `~/.ssh/id_ed25519.pub`),
   - more [git identities](#git-identities), each for some folders,
   - the [macOS settings](#macos-settings) (default: no).

   `install.sh` shows the [machine file](#machine-file) and writes it when you agree. Later runs ask nothing.
3. When a key of the machine file is missing, `install.sh` makes it with `ssh-keygen`, which asks for a passphrase. Upload the new public key to your git host as an authentication key and as a signing key.
4. Open a new terminal.
5. Read the output of [`./recon`](#recon) at the end of the install. It lists what is still different, each with a fix. After a fix, run `./recon` again.

You can run `install.sh` again at any time. It changes only what is missing or different. When a file is in the place of a link, `install.sh` backs it up as `<path>.bak.<epoch>` first.

## Fork this repo

The repo has no names, e-mail addresses or keys: these are in the machine file. But the configs are the choices of the author. Look at these files first:

| Topic | File | What to change |
| --- | --- | --- |
| Packages | `homebrew/<group>.Brewfile` | Remove what you do not use. A new file is a new group. |
| Shell | `zsh/.zshrc` | Oh My Zsh plugins, the Go, Rust, Bun and fnm paths, the Colima `DOCKER_HOST`. |
| Aliases | `zsh/aliases.sh` | `claudeorch` needs the author's `~/Developer/cockpit` and Herdr. Delete it. |
| Terminal | `rex/init.lua` | Rex key bindings. It has none yet. Rex keeps the theme and the font in its Settings window, not in the repo. |
| Prompt | `starship/starship.toml` | It has only `command_timeout`. Add your Starship modules. |
| Editor | `zed/settings.json` | Zed has no include file, so the whole file is shared. Keep private values out. |
| History | `atuin/config.toml` | Only the keys that differ from the Atuin defaults. |
| git | `git/config` | `core.editor = vim`, the pull and push settings, the aliases. |
| macOS | `macos/defaults.sh` | These are the values of the author. Put in your values, or answer no to the question. |

- `zsh/.zshrc` expects Homebrew in `/opt/homebrew` (Apple silicon). On an Intel Mac, change these paths.
- In `macos/defaults.sh`, put only keys that you set yourself, at the value of your Mac: `defaults read <domain> <key>`.
- Line 1 of a Brewfile is the description that the setup question shows.
- `ls`, `la`, `ll`, `tree` and `lt` in `zsh/aliases.sh` are functions, not aliases. They use [eza](https://github.com/eza-community/eza) only when stdin is a terminal, else the system `ls` and `tree`: eza reads file names from a stdin that is not a terminal, so in a script or an AI agent's shell it waits forever.

These never go into the repo:

- the machine file `~/.config/dotfiles/machine.conf`,
- the files of the local layer (see [Local files](#local-files)),
- the generated git files `~/.config/git/identity*` and `~/.config/git/allowed_signers`,
- SSH keys, and app data such as the Atuin history in `~/.local/share/atuin`.

`.gitignore` ignores `*.local`, `*.bak.*` and `machine.conf`, so such a file in the repo folder is never committed.

**The local layer** holds what is only for one Mac. Each tool has one untracked file outside the repo. The file loads after the repo config, so its values win. Put PATH entries, exports, aliases and packages for one Mac there, not into the tracked files.

## Daily use

- **Add a package:** add it to the right `homebrew/<group>.Brewfile`, then run `./install.sh`. For this Mac only, add it to `~/.config/homebrew/Brewfile.local`.
- **Remove a package:** remove its line, then run `./install.sh --cleanup`.
- **Edit a config:** save the file. The change is live in the next shell or git command.
- **Change the package groups, identities or macOS settings of this Mac:** run `./install.sh --setup`. Or edit the machine file, then run `./install.sh`.
- **Get the changes of the repo:** `git pull`, then `./install.sh`.
- **Check this Mac:** `./recon`, or `./recon --quick` without the Homebrew checks.
- **Reload zsh:** `reload` (an alias for `source ~/.zshrc`).

## install.sh

```sh
./install.sh            # set up or sync this Mac
./install.sh --setup    # ask the machine questions again, then install
./install.sh --cleanup  # install, then uninstall the packages that are in no Brewfile of this Mac
./install.sh --help
```

- **`--setup`** needs a terminal. The current values are the defaults. The old file stays as `machine.conf.bak.<epoch>`. Keys without a question (for example `colima.cpu`) stay in the file.
- **`--cleanup`** runs `brew bundle cleanup --force` on the same Brewfile text as the install: `core`, the groups of the machine file and `Brewfile.local`.
- **Exit codes:** 0 when the install is done, also when `./recon` finds differences. Another code: `install.sh` stopped before the end.

`install.sh` does these steps in this order:

1. It asks the machine questions: on the first run, or with `--setup`.
2. It makes the missing [local files](#local-files) from the templates in `local/`.
3. It installs the Homebrew packages in one `brew bundle install`.
4. It links the docker CLI plugins, sets the Colima resources (the first run starts Colima), and installs the latest Node.js LTS with fnm. It skips each tool that is not installed.
5. It installs [Oh My Zsh](https://ohmyz.sh) and the plugins zsh-autosuggestions, zsh-syntax-highlighting and zsh-completions. Later runs update the plugins with `git pull --ff-only`.
6. It makes the [links](#links) and writes the [git identity files](#git-identities).
7. It applies the [macOS settings](#macos-settings), only with `macos.defaults = true`.
8. It runs [`./recon`](#recon).

### Links

| Repo file | Link |
| --- | --- |
| `zsh/.zshrc` | `~/.zshrc` |
| `zsh/aliases.sh` | `~/.config/zsh/aliases.sh` |
| `rex/init.lua` | `~/.config/rex/init.lua` |
| `zed/settings.json` | `~/.config/zed/settings.json` |
| `atuin/config.toml` | `~/.config/atuin/config.toml` |
| `starship/starship.toml` | `~/.config/starship.toml` |
| `git/config` | `~/.config/git/config` |
| `git/ignore` | `~/.config/git/ignore` |

The docker CLI plugins `docker-compose` and `docker-buildx` are linked into `~/.docker/cli-plugins/` when they are installed (`dev` group).

## Machine file

`~/.config/dotfiles/machine.conf` holds the facts of this Mac. It is in git-config format and is never in the repo. `local/machine.conf.example` shows all keys with placeholders.

| Key | Meaning |
| --- | --- |
| `packages.group` | One line for each extra package group. `core` is always installed. |
| `git.default` | The label of the default identity. The first run uses `default`. |
| `git.sign` | Sign commits and tags with SSH. Default `true`. |
| `identity.<label>.email` | Required for each identity. |
| `identity.<label>.name` | Required for the default identity. Optional for the others. |
| `identity.<label>.signingKey` | A public key. Default: the key of the default identity, else `~/.ssh/id_ed25519.pub`. |
| `identity.<label>.sshKey` | Optional private key for push. |
| `identity.<label>.folder` | One line for each folder that uses this identity. The default identity has no folder. |
| `macos.defaults` | Apply the macOS settings, and let `./recon` check them. Default `false`. |
| `colima.cpu`, `colima.memory` | Optional Colima resources (memory in GB). Default 8 CPU and 16 GB. No setup question. |

- **Edit the file:** with an editor, or `git config -f ~/.config/dotfiles/machine.conf <key> <value>`. Then run `./install.sh`.
- **No terminal:** when the file is missing and there is no terminal for the questions, `install.sh` stops. Copy `local/machine.conf.example` to `~/.config/dotfiles/machine.conf`, edit it, then run `./install.sh` again.

## Package groups

Each `homebrew/<group>.Brewfile` is one group. Every Mac gets `core`. The machine file selects the other groups.

| Group | Contents |
| --- | --- |
| `core` | Shell tools (eza, bat, fd, ripgrep, fzf, jq, yq, tree, wget, curl, Starship, Atuin, GnuPG), Rex, JetBrains Mono fonts |
| `dev` | Go, Rust, Python, Node (fnm, Bun, pnpm), Task, Docker with Colima, gh, glab, pre-commit, golangci-lint, ShellCheck, poppler |
| `cloud` | AWS CLI with the SSM plugin, Kubernetes, Flux, OpenTofu, Terraform, Terragrunt, Trivy, conftest, Aiven, buf, Atlas, Temporal, psql |
| `ai` | Claude Code, Claude, Codex, Antigravity, CodeRabbit, Open Code Review, Herdr, ChatGPT |
| `apps` | Brave, Amethyst, Zed, JetBrains Toolbox, superwhisper |

- `install.sh`, `./recon` and `--cleanup` read one text: `core`, the selected groups, then `~/.config/homebrew/Brewfile.local`. So a package of a selected group or of the local file never counts as extra, and `--cleanup` never removes it.
- A tap goes into the group that needs it.
- Homebrew loads a formula from a third-party tap only when it is trusted. Put the trust on the `tap` line: `tap "oven-sh/bun", trusted: { formula: "bun" }`. `--cleanup` removes all trust that is not in the Brewfiles.

## Local files

`install.sh` copies each template from `local/` to its place, only when the file is missing. It never changes a local file that exists.

| Tool | Local file | How it loads |
| --- | --- | --- |
| zsh | `~/.zshrc.local`, then `~/.zshrc.work` | The end of `zsh/.zshrc` sources each one that exists. `~/.zshrc.work` has no template. |
| git | `~/.gitconfig` | Git reads it after `~/.config/git/config`. |
| Rex | `~/.config/rex/local.lua` | The last lines of `rex/init.lua` load it with `require("local")`. Load a change into a running Rex with `rex config reload`. |
| Homebrew | `~/.config/homebrew/Brewfile.local` | `install.sh` installs it with the package groups. It can add packages, not remove them. |

- **Keep `~/.gitconfig`, also when it is empty.** When it exists, `git config --global` writes into it. Without it, git writes into the repo file `git/config`.
- **Lines that a tool installer adds:** some installers append lines to `~/.zshrc`, which is a link into the repo. `./recon` reports the changed repo file. Move the lines into `~/.zshrc.local`, then run `git restore zsh/.zshrc`.

## Git identities

`git/config` has no name, no e-mail, no key and no folder. The identities are in the machine file. On each run, `install.sh` generates these untracked files from it:

| File | Content |
| --- | --- |
| `~/.config/git/identity` | The `[user]` block of the default identity, the SSH signing setup, then one `includeIf "gitdir:<folder>"` rule for each folder of the other identities. `git/config` includes this file. |
| `~/.config/git/identity.<label>` | One file for each other identity: its `[user]` keys that are set, and `core.sshCommand` when it has an `sshKey`. |
| `~/.config/git/allowed_signers` | One line for each identity: its e-mail and its signing key. With it, `git log --show-signature` shows `Good "git" signature`. |

- Line 1 of each file is `# Generated by install.sh from ~/.config/dotfiles/machine.conf. Do not edit.` Change the machine file, not these files.
- When you remove an identity, its `identity.<label>` file stays. `./recon` reports it; delete it.
- With `git.sign = false`, the files have no signing setup, and `allowed_signers` is not written.
- `install.sh` makes a missing key, but never changes a key that exists.
- When two identities share a signing key, `git log --show-signature` shows the e-mail of the identity that comes first in the machine file. The signature is good. To see the correct e-mail, give each identity its own `signingKey`.
- Identities do not go into `git/config` or `~/.gitconfig`. Git reads `~/.gitconfig` last, so a `[user]` key there wins in all folders.

**Add an identity for some folders.** Add its keys to the machine file, then run only the git step. From the repo folder:

```sh
git config -f ~/.config/dotfiles/machine.conf identity.client.email you@client.example
git config -f ~/.config/dotfiles/machine.conf --add identity.client.folder '~/Developer/client/'
/bin/bash -c 'source ./install.sh; install_git_config; install_git_identities'
```

The last line needs no Homebrew and changes nothing else. A full `./install.sh` does the same step, and `./install.sh --setup` asks for the identities again.

## macOS settings

`macos/defaults.sh` holds a list of macOS settings (Finder, Dock, keyboard, trackpad) as `defaults` keys with their values. `install.sh` runs it only when the machine file has `macos.defaults = true`.

- The script writes a key only when its value on this Mac is different. Then it restarts Finder or the Dock, when one of their keys changed. Keyboard and trackpad keys apply to apps that start after the change, some only after the next login.
- The values are those of the Mac where the list was made. A key that was not set there uses the macOS default and is not in the list.
- `./recon` (check 13) compares the list with this Mac, with `defaults read` only.
- To run it alone: `macos/defaults.sh`. It ignores `macos.defaults`.

## recon

```sh
./recon          # all 13 checks, about 8 seconds
./recon --quick  # without the two Homebrew checks, less than 1 second
```

`./recon` compares this Mac with the repo and the machine file. It only reads: it changes no file and installs nothing. For each difference, it prints one line with the area, the difference and a fix. The last line is a summary:

```text
link    ~/.zshrc is a file, not a link to zsh/.zshrc       fix: ./install.sh
brew    extra: cask warp                                   fix: add to a Brewfile, or ./install.sh --cleanup
recon: 2 differences (13 checks)
```

When all is correct, the only line is `recon: in sync (13 checks)`.

| # | Area | What recon checks |
| --- | --- | --- |
| 1 | `machine` | The machine file exists and git can read it. `git.default` names an identity, the default identity has a name, each identity has an e-mail and a valid label, each package group has a Brewfile. |
| 2 | `link` | Each [link](#links) points into the repo. The docker CLI plugins only when they are installed. |
| 3 | `local` | The [local files](#local-files) that have a template exist. |
| 4 | `git` | The [generated git files](#git-identities) have the text that the machine file gives. |
| 5 | `git` | No generated `identity.<label>` file is left from an identity that you removed. |
| 6 | `git` | `~/.gitconfig` and `git/config` have no `user.*` key and no `includeIf` rule. |
| 7 | `key` | Each signing key and SSH key of the machine file exists. |
| 8 | `zsh` | Oh My Zsh and its three plugins exist. |
| 9 | `backup` | No `<path>.bak.<epoch>` backup from `install.sh` is next to a link. |
| 10 | `repo` | No tracked file of the repo has uncommitted changes. |
| 11 | `brew` | Each package of the Brewfiles of this Mac is installed (`missing: ...`). |
| 12 | `brew` | Each installed package is in a Brewfile of this Mac (`extra: ...`). |
| 13 | `macos` | Only with `macos.defaults = true`: each setting of `macos/defaults.sh` has its value on this Mac. |

- **Exit codes:** 0 in sync, 1 differences, 2 usage error, 3 `recon` itself failed.
- **Skipped checks:** without a machine file, checks 4, 5, 7, 11, 12 and 13 do not run. Without Homebrew, recon prints one `brew` line instead of checks 11 and 12. The summary line shows the number of skipped checks.
- **No values in the output:** the lines name files, keys and labels, never an e-mail address or a key. You can paste them.

## Layout

```text
.
├── install.sh              # the installer; asks the machine questions on the first run
├── recon                   # read-only: compares this Mac with the repo and the machine file
├── lib/common.sh           # shared helpers of install.sh and recon
├── homebrew/               # package groups: <group>.Brewfile
├── zsh/
│   ├── .zshrc              # Oh My Zsh, PATH, fzf, Atuin, Starship
│   └── aliases.sh          # docker and kubernetes shortcuts; ls, la, ll, tree, lt
├── rex/init.lua            # Rex key bindings; loads ~/.config/rex/local.lua
├── zed/settings.json       # Zed settings (the whole file)
├── atuin/config.toml       # Atuin: only the keys that differ from the defaults
├── starship/starship.toml  # Starship: the default prompt with a longer command_timeout
├── macos/defaults.sh       # macOS settings (Finder, Dock, keyboard, trackpad)
├── git/
│   ├── config              # generic git config; includes ~/.config/git/identity
│   └── ignore              # global gitignore
├── local/                  # templates of the local files and machine.conf.example
├── AGENTS.md               # guide for AI coding agents (CLAUDE.md points to it)
└── LICENSE                 # MIT
```

## License

[MIT](LICENSE).
