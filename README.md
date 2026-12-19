# dotfiles

macOS dotfiles for zsh, [Rex](https://www.superlogical.com/rex), git and [Homebrew](https://brew.sh), with settings for Zed, [Ardia](https://ardia.dev), Atuin, Starship and macOS. `./install.sh` sets up a Mac. `./recon` shows where a Mac differs from the repo.

The configs are links into the repo, so the repo is the source of truth. Each Mac keeps its git identities and package groups in a machine file outside the repo. You can fork the repo without sharing those details.

## New Mac

On a new Mac, do these steps in this order, in one terminal window. On a Mac that has Homebrew, go to [Quick start](#quick-start).

1. Install Homebrew. Your macOS user must be an administrator: the installer asks for your password. When they are missing, it also installs the Xcode Command Line Tools, which include git.

   ```sh
   /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
   ```

2. Put `brew` on the PATH of this terminal. Do not add the lines that Homebrew shows for `~/.zprofile`: after the install, `zsh/.zshrc` does this in each new shell.

   ```sh
   eval "$(/opt/homebrew/bin/brew shellenv)"
   ```

3. Clone the repo with its HTTPS URL. This Mac has no SSH key for your git host yet, so an SSH URL fails.

   ```sh
   git clone https://github.com/<you>/dotfiles.git ~/Developer/dotfiles
   ```

4. Run the installer, and answer its questions (see [Quick start](#quick-start), step 2).

   ```sh
   cd ~/Developer/dotfiles
   ./install.sh
   ```

5. Upload each new public key to your git host, for authentication and signing. Then change the remote of the repo to SSH.

   ```sh
   git remote set-url origin git@github.com:<you>/dotfiles.git
   ```

6. With the `dev` group, open Kiri once. It sets up its `kiri` docker context and its commands in `~/.kiri/bin`. If Kiri adds lines to `~/.zshrc`, run `~/.kiri/bin/kiri setup --no-profiles`. This command removes the lines. `~/.zshrc` is a link into the repo, and `zsh/.zshrc` adds `~/.kiri/bin` itself.
7. Open Rex (the `core` group installs it) or a new terminal window. Then run `./recon` in the repo folder. It shows what is still different.

## Quick start

On a new Mac, do the steps of [New Mac](#new-mac) first.

You need:

- macOS on Apple silicon. On an Intel Mac, adjust the `/opt/homebrew` paths for Homebrew and Rust in `zsh/.zshrc`.
- git, from the Xcode Command Line Tools: `xcode-select --install`.
- Homebrew. When `brew` is missing, `install.sh` asks its questions, prints the Homebrew install command and stops. Install Homebrew, then run `./install.sh` again.

Steps:

1. Clone the repo into the folder where it stays. The links point into this folder.

   ```sh
   git clone <repo-url> ~/Developer/dotfiles
   cd ~/Developer/dotfiles
   ./install.sh
   ```

2. Answer the questions on the first run.
   - Choose [package groups](#package-groups). Press Enter for all groups or type `none` for `core` only.
   - Enter your name and default e-mail.
   - Choose whether to sign commits and tags with SSH and which key to use (default `~/.ssh/id_ed25519.pub`). Optionally, give an SSH key for push.
   - Add any [git identities](#git-identities) for specific folders. Enter one folder for each question.
   - Give each key path with `~/` or `/` at the start. Keep keys outside the repo folder.
   - Choose whether to apply the [macOS settings](#macos-settings). The default is no.

   `install.sh` shows the [machine file](#machine-file) and writes it when you agree. Later runs use that file and skip these questions unless you pass `--setup`.
3. If both files of a configured SSH key pair are missing, `ssh-keygen` creates the pair and asks for a passphrase, even on later runs. If only one file is missing, repair the pair manually. Upload each new public key to your git host for authentication and signing.
4. Open a new terminal.
5. Read the output of [`./recon`](#recon) at the end of the install. It lists what is still different, each with a fix. After a fix, run `./recon` again.

You can run `install.sh` again at any time. It changes what is missing or different, and it updates the zsh plugins and the Node.js LTS. Before it replaces a file with a link, it backs up the file as `<path>.bak.<epoch>`.

## Fork this repo

The repo has no names, e-mail addresses or keys: these are in the machine file. But the configs are the choices of the author. Look at these files first:

| Topic | File | What to change |
| --- | --- | --- |
| Packages | `homebrew/<group>.Brewfile` | Remove what you do not use. A new file is a new group. |
| Shell | `zsh/.zshrc` | Oh My Zsh plugins, the Go, Rust, Bun, fnm and Kiri paths, the Kiri `DOCKER_HOST` (only when Kiri is set up and `DOCKER_HOST` is not set). |
| Aliases | `zsh/aliases.sh` | Docker, Kiri and kubectl shortcuts, and `developer` (`cd ~/Developer`). Keep what you use. |
| Terminal | `rex/init.lua` | Rex key bindings. It has none yet. Rex keeps the theme and the font in its Settings window, not in the repo. |
| Prompt | `starship/starship.toml` | It has only `command_timeout`. Add your Starship modules. |
| Editor | `zed/settings.json` | Zed has no include file, so the whole file is shared. Keep private values out. |
| Browser | `ardia/config.json` | Only the Ardia settings that differ from the defaults. `ardia config list` shows all settings. |
| History | `atuin/config.toml` | Only the keys that differ from the Atuin defaults. |
| git | `git/config` | `core.editor = vim`, the fetch, pull and push settings, the aliases. |
| macOS | `macos/defaults.sh` | These are the values of the author. Put in your values, or answer no to the question. |

- In `macos/defaults.sh`, put only keys that you set yourself, at the value of your Mac: `defaults read <domain> <key>`.
- Line 1 of a Brewfile is the description that the setup question shows.
- With [eza](https://github.com/eza-community/eza) installed, `zsh/aliases.sh` defines `ls`, `la`, `ll`, `tree` and `lt` as functions. They use eza only when stdin is a terminal. Otherwise they run the system `ls` or `tree`, because eza waits for input when stdin is not a terminal. Without eza, the file defines only `ls`, `la` and `ll` as listing aliases.

These never go into the repo:

- the machine file `~/.config/dotfiles/machine.conf`,
- the files of the local layer (see [Local files](#local-files)),
- the generated git files `~/.config/git/identity*` and `~/.config/git/allowed_signers`,
- SSH keys, and app data such as the Atuin history in `~/.local/share/atuin`.

`.gitignore` ignores `*.local`, `*.bak.*` and `machine.conf`, so such a file in the repo folder is never committed.

Put PATH entries, exports, aliases and packages for one Mac only into the [local files](#local-files). Each local file loads after the repo config, so its values win.

## Daily use

- **Add a package:** add it to the right `homebrew/<group>.Brewfile`, then run `./install.sh`. For this Mac only, add it to `~/.config/homebrew/Brewfile.local`.
- **Remove a package:** remove its line, then run `./install.sh --cleanup`. It shows the packages that it removes and asks first.
- **Edit a config.** A new shell picks up zsh changes. Git reads changes on its next command. To reload Rex, run `rex config reload`.
- **Change the package groups, identities or macOS settings of this Mac:** run `./install.sh --setup`. Or edit the machine file, then run `./install.sh`.
- **Update the repo.** Run `git pull`, read the [upgrade notes](#upgrade-notes), then run `./install.sh`.
- **Check this Mac:** `./recon`, or `./recon --quick` without the Homebrew checks.
- **Reload zsh:** `reload` (an alias for `source ~/.zshrc`).

## install.sh

```sh
./install.sh            # set up or sync this Mac
./install.sh --setup    # ask the machine questions again, then install
./install.sh --cleanup  # also remove packages that are in no Brewfile (asks first)
./install.sh --help
```

- **`--setup`** needs a terminal. It uses current values as defaults and saves the old file as `machine.conf.bak.<epoch>`. It rebuilds `packages.*`, `git.*`, `identity.*` and `macos.defaults`. Other keys such as `kiri.cpu` carry over.
- **`--cleanup`** runs after `brew bundle install`, with the same [package list](#package-groups). It shows each installed package that is in no Brewfile of this Mac, then asks before it removes them. Without a terminal, it removes nothing.
- **Machine file check.** A problem in the machine file stops `install.sh` before Homebrew runs. Examples: a package group without a Brewfile, a key path that does not start with `~/` or `/`.
- **Exit codes.** A completed install returns 0 even if `./recon` finds differences or fails. Both produce a warning. A nonzero exit means the installer stopped early.

`install.sh` does these steps in this order:

1. It asks the machine questions: on the first run, or with `--setup`. Then it checks the machine file.
2. It makes the missing [local files](#local-files) from the templates in `local/`.
3. It installs the Homebrew packages in one `brew bundle install`.
4. It links the Docker CLI plugins, sets the Kiri CPU and memory in `~/.kiri/vm.json` and installs the latest Node.js LTS with fnm. It skips missing tools. Kiri applies new CPU and memory values at its next VM start. If Kiri runs with other values, `install.sh` prints the restart command, because a restart stops the running containers.
5. It installs [Oh My Zsh](https://ohmyz.sh) and the plugins zsh-autosuggestions, zsh-syntax-highlighting and zsh-completions. Plugin updates use `git pull --ff-only`.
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
| `ardia/config.json` | `~/.config/ardia/config.json` |
| `git/config` | `~/.config/git/config` |
| `git/ignore` | `~/.config/git/ignore` |

The docker CLI plugins `docker-compose` and `docker-buildx` are linked into `~/.docker/cli-plugins/` when they are installed (`dev` group).

## Machine file

`~/.config/dotfiles/machine.conf` holds the facts of this Mac. It is in git-config format and is never in the repo. `local/machine.conf.example` shows all keys with placeholders.

| Key | Meaning |
| --- | --- |
| `packages.group` | One line for each extra package group. `core` is always installed. |
| `git.default` | The default identity label (initially `default`). Use only lowercase letters, digits and hyphens in all identity labels. |
| `git.sign` | Sign commits and tags with SSH. Default `true`. |
| `identity.<label>.email` | Required for each identity. |
| `identity.<label>.name` | Required for the default identity. Optional for the others. |
| `identity.<label>.signingKey` | A public key. Default: the key of the default identity, else `~/.ssh/id_ed25519.pub`. |
| `identity.<label>.sshKey` | Optional private key for push and fetch (`core.sshCommand`). Default: the `sshKey` of the default identity, else the normal SSH setup. |
| `identity.<label>.folder` | One line for each folder that uses this identity. Required for each identity that is not the default. The default identity has no folder. |
| `macos.defaults` | Apply the macOS settings, and let `./recon` check them. Default `false`. |
| `kiri.cpu`, `kiri.memory` | Optional Kiri resources (memory in GB). Default 8 CPU and 16 GB. No setup question. |

- **Edit the file** with an editor or `git config -f ~/.config/dotfiles/machine.conf <key> <value>`. To append another `packages.group` or `identity.<label>.folder`, put `--add` before `<key>`. Then run `./install.sh`.
- **Key paths** start with `~/` or `/`. Keep the keys outside the repo folder: `install.sh` stops on a key path in the repo.
- **No terminal:** when the file is missing and there is no terminal for the questions, `install.sh` stops. Copy `local/machine.conf.example` to `~/.config/dotfiles/machine.conf`, edit it, then run `./install.sh` again.

## Package groups

Each `homebrew/<group>.Brewfile` is one group. Every Mac gets `core`. The machine file selects the other groups.

| Group | Contents |
| --- | --- |
| `core` | Shell tools (eza, bat, fd, ripgrep, fzf, jq, yq, tree, wget, curl, Starship, Atuin, GnuPG), Rex, JetBrains Mono fonts |
| `dev` | Go, Rust, Python, Node (fnm, Bun, pnpm), Task, Docker with Kiri, gh, glab, pre-commit, golangci-lint, ShellCheck |
| `cloud` | AWS CLI with the SSM plugin, Kubernetes, Flux, OpenTofu, Terraform, Terragrunt |
| `ai` | Claude Code, Codex, Antigravity, Open Code Review |
| `apps` | Ardia, Amethyst, Zed, superwhisper |

- `install.sh`, `./recon` and `--cleanup` read one text: `core`, the selected groups, then `~/.config/homebrew/Brewfile.local`. So a package of a selected group or of the local file never counts as extra, and `--cleanup` never removes it. A selected group without a Brewfile stops `install.sh`, and `./recon` then skips its Homebrew checks.
- The local Brewfile only adds packages. It cannot remove a package of a group.
- A tap goes into the group that needs it.
- Homebrew loads a formula from a third-party tap only when it is trusted. Put the trust on the `tap` line: `tap "oven-sh/bun", trusted: { formula: "bun" }`. `--cleanup` removes all trust that is not in the Brewfiles.

## Local files

`install.sh` copies each template of `local/` to its place, only when the file is missing. It never changes a local file that exists. It backs up a link to a missing file, then copies the template. It does not copy `local/machine.conf.example`: that file only shows the keys of the [machine file](#machine-file).

| Tool | Local file | How it loads |
| --- | --- | --- |
| zsh | `~/.zshrc.local`, then `~/.zshrc.work` | The end of `zsh/.zshrc` sources each one that exists. `~/.zshrc.work` has no template. |
| git | `~/.gitconfig` | Git reads it after `~/.config/git/config`. |
| Rex | `~/.config/rex/local.lua` | The last lines of `rex/init.lua` load it with `require("local")`. |
| Homebrew | `~/.config/homebrew/Brewfile.local` | `install.sh` installs it with the package groups. It can add packages, not remove them. |

- **Keep `~/.gitconfig`, also when it is empty.** When it exists, `git config --global` writes into it. Without it, git writes into the repo file `git/config`.
- **Installer edits.** Some tools append lines to `~/.zshrc`, a link into the repo. If `./recon` reports changes, review `git diff HEAD -- zsh/.zshrc`. Move only the lines the tool added to `~/.zshrc.local` and keep your other edits.

## Git identities

`git/config` has no name, no e-mail, no key and no folder. The identities are in the machine file. On each run, `install.sh` generates these untracked files from it:

| File | Content |
| --- | --- |
| `~/.config/git/identity` | The `[user]` block of the default identity, the SSH signing setup, its `sshKey`, then one `includeIf "gitdir:<folder>"` rule for each folder of the other identities. `git/config` includes this file. |
| `~/.config/git/identity.<label>` | One file for each other identity: all values that it uses, also the values that it takes from the default identity. So two identities never mix in a folder. |
| `~/.config/git/allowed_signers` | One line per identity whose public signing key exists. Git uses the e-mail and key to verify signatures. |

- Line 1 of each file is `# Generated by install.sh from ~/.config/dotfiles/machine.conf. Do not edit.` Change the machine file, not these files. When a file has a different line 1, or is a link, `install.sh` backs it up as `<path>.bak.<epoch>`, then writes it.
- When you remove an identity, its `identity.<label>` file stays. `./recon` reports it; delete it.
- With `git.sign = false`, the files have no signing setup, and `allowed_signers` is not written.
- When two identities share a signing key, `git log --show-signature` shows the e-mail of the identity that comes first in the machine file. The signature is good. To see the correct e-mail, give each identity its own `signingKey`.
- Identities do not go into `git/config` or `~/.gitconfig`. Git reads `~/.gitconfig` last, so a `[user]` key there wins in all folders.

**Add an identity for some folders.** Add its keys to the machine file, then run only the git step, from the repo folder. This step does not make the [local files](#local-files), so `~/.gitconfig` must exist first.

```sh
git config -f ~/.config/dotfiles/machine.conf identity.client.email you@client.example
git config -f ~/.config/dotfiles/machine.conf --add identity.client.folder '~/Developer/client/'
/bin/bash -c 'source ./install.sh; install_git_config; install_git_identities'
```

The last line needs no Homebrew. It can replace both git [links](#links), generate SSH keys and update all generated identity files. A full `./install.sh` includes this step.

## macOS settings

`macos/defaults.sh` holds a list of macOS settings (Finder, Dock, keyboard, trackpad) as `defaults` keys with their values. `install.sh` runs it only when the machine file has `macos.defaults = true`.

- The script writes a key only when its value on this Mac is different. Then it restarts Finder or the Dock, when one of their keys changed. `AppleShowAllExtensions` (in `NSGlobalDomain`) also restarts Finder. Keyboard and trackpad keys apply to apps that start after the change, some only after the next login.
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
| 1 | `machine` | The machine file exists and git can read it. `git.default` names an identity, and the default identity has a name. Each identity has an e-mail and a valid label, and each other identity has a folder. Key paths start with `~/` or `/` and are outside the repo. Each package group has a Brewfile. `git.sign` and `macos.defaults` are `true` or `false`. |
| 2 | `link` | Each [link](#links) points into the repo, to a file that exists. Each docker CLI plugin that is installed points into Homebrew. |
| 3 | `local` | The [local files](#local-files) that have a template exist as files. |
| 4 | `git` | The [generated git files](#git-identities) are files, not links, with the text that the machine file gives. |
| 5 | `git` | Each generated `identity.<label>` file belongs to a current non-default identity. |
| 6 | `git` | Git can read `~/.gitconfig` and `git/config`. They have no `user.*` key and no `includeIf` rule. |
| 7 | `key` | Each configured `sshKey` private key exists. With signing enabled, each public signing key also exists. |
| 8 | `zsh` | The files of Oh My Zsh (`oh-my-zsh.sh`) and of its three plugins exist. |
| 9 | `backup` | No `<path>.bak.<epoch>` backup from `install.sh` is next to a link, a local file or a generated git file. |
| 10 | `repo` | No tracked file of the repo has uncommitted changes. |
| 11 | `brew` | Each package of the Brewfiles of this Mac is installed (`missing: ...`). |
| 12 | `brew` | Each installed package is in a Brewfile of this Mac (`extra: ...`). |
| 13 | `macos` | Only with `macos.defaults = true`: each setting of `macos/defaults.sh` has its value on this Mac. |

- **Exit codes:** 0 in sync, 1 differences, 2 usage error, 3 a check could not complete or `recon` itself failed. For example, `brew bundle` or `git status` failed. Such a check prints its line, and the summary counts it.
- **Skipped checks.** If the machine file is missing, unreadable or malformed, `recon` skips checks 4, 5, 7, 11, 12 and 13. It also skips check 4 for invalid git identities, and checks 11 and 12 for a package group problem. Only a full run warns when Homebrew is missing, with one `brew` line in place of checks 11 and 12. The summary counts skipped checks.
- **No values in the output:** the lines name files, keys and labels. They never show an e-mail address, a key, an `includeIf` folder or the error text of a tool. You can paste them.

## Upgrade notes

- Kiri replaced Colima in the `dev` group. `./install.sh` installs the Kiri app. Open it once, see [New Mac](#new-mac), step 6. The machine file keys `colima.cpu` and `colima.memory` are now `kiri.cpu` and `kiri.memory`. To remove Colima, run `colima delete` for each profile, then `./install.sh --cleanup` (it removes `colima` and `lima`). Then delete `~/.colima`, and remove the `Include` line for `.colima/ssh_config` from `~/.ssh/config`. Colima added that line.
- Ardia replaced Brave in the `apps` group. `./install.sh` installs Ardia and links `~/.config/ardia/config.json`. To keep Brave, add `cask "brave-browser"` to `~/.config/homebrew/Brewfile.local`. Else `--cleanup` removes it.
- Rex replaced Ghostty. Delete the old link `~/.config/ghostty/config`. It points to a deleted file. No group includes the `ghostty` cask now, so `--cleanup` removes it unless `~/.config/homebrew/Brewfile.local` lists it.
- These packages left the shared groups. To keep one, copy its line into `~/.config/homebrew/Brewfile.local`, with the tap line and the options. `./install.sh --cleanup` shows the packages that it removes and asks first.

  ```ruby
  tap "ariga/tap", trusted: { formula: "atlas" }
  brew "ariga/tap/atlas"
  brew "aiven-client"
  brew "buf"
  brew "conftest"
  brew "herdr"
  brew "poppler"
  brew "postgresql@18", link: true
  brew "temporal"
  brew "trivy"
  cask "chatgpt"
  cask "claude"
  cask "coderabbit"
  cask "herdr-app"
  cask "jetbrains-toolbox"
  ```

- Each generated `identity.<label>` file now has all values of its identity. `./recon` reports the old files. Run `./install.sh` to write them again.
- `git/config` no longer has `fetch.pruneTags`. `git fetch` now keeps local tags that the remote does not have.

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
├── ardia/config.json       # Ardia: only the settings that differ from the defaults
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
