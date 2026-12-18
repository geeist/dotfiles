# AGENTS.md

macOS dotfiles (zsh, Rex, git, Homebrew, Zed, Ardia, Atuin, Starship, macOS settings) that other people can fork. `install.sh` sets up a Mac from the repo and a local machine file; `recon` reports where the Mac differs. `README.md` is the guide for people and holds the reference tables (machine file keys, package groups, local files, recon checks). This file holds what you need to change the repo safely.

## Commands

- `./recon`: read-only compare of this Mac with the repo and the machine file, about 8 s. `./recon --quick` skips the two `brew bundle` checks (less than 1 s). Run it at any time. Exit 0 in sync, 1 differences, 2 usage error, 3 a check could not complete or recon failed.
- `./install.sh`: sets up or syncs this Mac, from any cwd, safe to run again. It installs packages, replaces files with links, and can run `ssh-keygen` and write `~/.kiri/vm.json`. Run it only when the user asks.
- `./install.sh --setup`: asks the machine questions again (needs a terminal). `./install.sh --cleanup`: shows each Homebrew package that is in no Brewfile of this Mac, and uninstalls them after a yes (needs a terminal).
- Only the git step, from the repo folder: `/bin/bash -c 'source ./install.sh; install_git_config; install_git_identities'`. Use `;`, not `&&`: in an `&&` list, `set -e` does not stop at an error.
- `macos/defaults.sh`: writes the macOS settings, whatever `macos.defaults` says.

There is no build, no test suite and no CI. After a change, `./recon` shows its effect on this Mac.

## Install flow

`main` in `install.sh` runs these steps in this order:

1. `preflight` (macOS, git) → `machine_setup` (the questions; only when the machine file is missing, or with `--setup`) → `machine_check` (a problem of the machine file stops the install) → `require_brew` (no `brew`: print the Homebrew install command and stop).
2. `install_local_files` → `brew_sync` (then `brew_cleanup` with `--cleanup`).
3. `install_docker_plugins` → `install_kiri_resources` → `install_fnm_node` → `install_oh_my_zsh` → `install_zsh_plugins`.
4. `install_zsh_config` → `install_aliases` → `install_git_config` → `install_git_identities` → `install_rex_config` → `install_zed_config` → `install_atuin_config` → `install_starship_config` → `install_ardia_config`.
5. `install_macos_defaults` (only with `macos.defaults = true`) → `run_recon`.

Why this order:

- `machine_setup` and `machine_check` need only git, so a new Mac answers the questions before Homebrew is installed. `machine_check` runs the same checks as recon check 1, so a missing group never makes `brew_sync` or `--cleanup` work with a part of the packages.
- The local files come before any tool, so `~/.gitconfig` exists before a tool runs `git config --global`.
- Plugins and the fnm Node LTS come before the `~/.zshrc` link, so a shell opened during the install finds them.
- `run_recon` only warns: `install.sh` returns 0 also when recon finds differences.

`install.sh` runs `main` only when it is executed. A shell that sources it gets only the functions, so one step can run alone. The source also sets `set -euo pipefail` in that shell, and `CLEANUP=0`.

## Files

- `install.sh`: the installer. `link_file` makes each link: no-op when the link is correct, else it backs up the old file as `<path>.bak.<epoch>` (`cp -RP`) and replaces it. It stops with an error when the repo file is missing. A new config gets a `link_file "$SCRIPT_DIR/<src>" "<dst>"` call in a new `install_*` function.
- `recon`: 13 checks, one line for each difference with a fix hint, then a summary line. Each check starts at a `# --- N. area` comment.
- `lib/common.sh`: sourced by both scripts, no side effects. `print_*`, the machine file reads (`machine_get*`, `machine_groups`, `machine_identities`) and checks (`machine_group_problems`, `machine_bool_problem`), `brewfiles` and `brew_cleanup_list`, and the git renders (`render_*`, `git_identity_problems`).
- `macos/defaults.sh`: the one list of macOS settings (`macos_settings`), `macos_setting_matches`, and `macos_apply` (only when executed). recon sources it.
- `homebrew/<group>.Brewfile`: one package group per file. `core` is on every Mac; the machine file selects the others.
- `local/*.example`: templates for the local layer, and `local/machine.conf.example` with all machine file keys.
- `zsh/`, `rex/`, `git/`, `zed/`, `ardia/`, `atuin/`, `starship/`: configs that `install.sh` links into `$HOME`. The repo is the source of truth: an edit is live in the next shell.

## Files outside the repo

Machine-specific, private and generated files stay outside the repo:

- **Machine file** `~/.config/dotfiles/machine.conf` (git-config format): package groups, git identities, `macos.defaults`, optional `kiri.cpu` / `kiri.memory`. `machine_setup` writes it. Without the file and without a terminal, `install.sh` stops and points to the example.
- **Generated git files**, written by `install_git_identities` from the identity keys. Line 1 is `GENERATED_LINE`.
  - `~/.config/git/identity`: the `[user]` block of `git.default`, the SSH signing block when `git.sign` is true, `core.sshCommand` when the default identity has an `sshKey`, then one `includeIf "gitdir:<folder>"` rule for each folder of each other identity. `git/config` includes this file.
  - `~/.config/git/identity.<label>`, one for each other identity: all values that it uses, also the ones that it takes from the default identity (name, signing key, `sshKey`). So no value of the default identity stays active in its folders. When no identity of the two has an `sshKey`, but another identity has one, the file sets `sshCommand = ssh`.
  - `~/.config/git/allowed_signers`, only with `git.sign = true`: one `<email> <type> <key>` line for each identity.
- **SSH keys:** `install_git_identities` runs `ssh-keygen -t ed25519` for a signing key or `sshKey` when both files of the pair are missing. It never changes a key that exists. A key path must start with `~/` or `/` and be outside the repo; `git_identity_problems` reports other paths.
- **Local layer:** `~/.zshrc.local`, `~/.zshrc.work` (no template), `~/.gitconfig`, `~/.config/rex/local.lua`, `~/.config/homebrew/Brewfile.local`. Each loads after the repo config, so its values win. The local Brewfile is different: it only adds packages, and cannot remove a package of a group. `install_local_files` copies a missing file from `local/*.example` and never changes a file that exists. It replaces a link to a missing file, after a backup.

## Lists to keep in step

`install.sh`, `recon` and the docs repeat some lists. A change on one side only makes recon report false differences or miss real ones.

- **New link:** the `link_file` call in `install.sh`, and `link_pairs` and `link_targets` in `recon`.
- **New local file:** a `local/<name>.example` template, a `copy_if_missing` line in `install_local_files`, `local_files` in `recon`, and the load line in the repo config.
- **New install step:** its call in `main`, in the right place of the order above.
- **New machine file key:** `local/machine.conf.example`. When `machine_setup` asks for it, also add it to the skip list of `machine_keep_other_keys`, else `--setup` writes it two times.
- **New macOS setting:** one line in `macos_settings` with the value that this Mac has now. `macos_apply` and recon check 13 read the same list.
- **New recon check:** its call and number in `main` of `recon`, the totals (`total=13`, and 11 with `--quick`), and the recon table in `README.md`.
- **Any change that a user sees:** the matching section of `README.md`.

## Non-obvious wiring

### Git

- **Machine file reads use `git_file_config`.** It reads only the named file, without the system and global git files. Else an error in `~/.gitconfig` makes each read fail, and `machine_groups` gives an empty list.
- **`~/.gitconfig` must exist.** Without it, `git config --global` writes into `~/.config/git/config`, which is the tracked `git/config`.
- **Identities live only in the machine file.** Git reads `~/.gitconfig` last, so a `[user]` key there wins in all folders. recon check 6 reports `user.*` and `includeIf` in `~/.gitconfig` and `git/config`. It gives the number of `includeIf` lines, not their folders.
- **The `includeIf` rules come after `[user]`** in the generated `identity`, so the folder identities win.
- **The renders print and never write.** `render_*` print to stdout, so recon compares the same text with the files. `install_git_identities` writes a file only when its text changed. The file of a removed identity stays; recon check 5 reports it.
- **`write_generated` never writes through a link.** It writes a temporary file in the same folder, then moves it into place. It backs up a link, and a file without `GENERATED_LINE`, as `<path>.bak.<epoch>` first.
- **An identity label** has only lowercase letters, digits and `-`, because it is a part of a file name and a git section name. Each identity that is not the default needs a folder.
- **Shared signing key:** `allowed_signers` is in machine file order. When identities share a key, `git log --show-signature` names the e-mail of the first line. The signature is good. Only a separate `signingKey` for each identity changes the name.

### Homebrew

- **One text for install, recon and `--cleanup`.** `brewfiles` prints `core`, the groups of the machine file, then `Brewfile.local`; `brew bundle ... --file=-` reads it from stdin. Point `brew bundle cleanup` only at this full text: with one group file alone, `--force` uninstalls the packages of the other groups.
- **Tap trust:** Homebrew loads a formula of a third-party tap only when it is trusted. Put the trust on the `tap` line, for the formula or cask only: `tap "oven-sh/bun", trusted: { formula: "bun" }`, `tap "libracoder/kiri", trusted: { cask: "kiri" }`. `--cleanup` sets the trust store to the `trusted:` entries of the text and removes all other trust.
- **Keg-only formulae need `link: true`** when their commands must be on PATH (for example `postgresql@18`, for `psql`). Without it, `brew bundle install` unlinks them.
- **The `dev` group can be off.** `install_docker_plugins` links only the installed docker CLI plugins. `install_kiri_resources` and `install_fnm_node` skip when their tool is missing. `zsh/.zshrc` adds `~/.kiri/bin` to PATH and sets `DOCKER_HOST` only when `~/.kiri/bin` exists, and it keeps a `DOCKER_HOST` that is set.
- **`--cleanup` asks first.** `brew_cleanup` shows the list from `brew bundle cleanup` (parsed by `brew_cleanup_list`, which recon check 12 also uses). It runs `--force` only after a yes on a terminal. Without a terminal, it removes nothing.

### recon

- **recon is read-only.** It runs no `brew bundle install`, no `--force`, no `git restore`, no `ssh-keygen`, and writes no file. `brew bundle cleanup` without `--force` only lists here, because stdin is the Brewfile text and stdout is captured. Check 10 uses `git status` with `GIT_OPTIONAL_LOCKS=0`, not `git diff`, because `git diff` can write `.git/index`.
- **recon prints no values.** Its lines name files, keys and labels, never an e-mail address, key material, an `includeIf` folder or the error text of a tool. People paste its output.
- **`diff_line` counts in the current shell.** Loops that call it read a here-doc (`done <<EOF`). A pipe runs the loop in a subshell and loses the count.
- **Exit 3:** `fail_line` reports a check that could not complete (for example `brew bundle` or `git status` failed). Then the exit is 3. An `EXIT` trap also turns a stop by `set -e` into exit 3, so an error never looks like "differences".
- **Skips:** without a readable machine file, checks 4, 5, 7, 11, 12 and 13 do not run. With a problem of the git keys (check 1), check 4 does not run. With a problem of the package groups (check 1), checks 11 and 12 do not run. Outside a git checkout, check 10 does not run. In a checkout that git cannot read, check 10 gives exit 3. Without `brew` on PATH, one `brew` difference line replaces checks 11 and 12. `--quick` leaves out 11 and 12 and reports 11 checks; check 13 still runs.

### Shell and bash

- **`install.sh`, `recon`, `lib/common.sh` and `macos/defaults.sh` run with `/bin/bash` 3.2.** Use newline or space lists: no associative arrays, `mapfile`, `read -i` or `${x,,}`. Under `set -u`, `"${a[@]}"` of an empty array fails.
- **Loops read lists from fd 3** when the body reads stdin: the questions in `machine_setup`, and `ssh-keygen` (passphrase) in `install_git_identities`.
- **`ls`, `la`, `ll`, `tree` and `lt` are functions** in `zsh/aliases.sh`, only when eza is installed. eza 0.23 reads file names from stdin when stdin is not a terminal, so in an agent's shell it waits forever. The functions run eza only when `[[ -t 0 ]]`, else `command ls` or `command tree`. An alias cannot make this check.
- **Plugin order in `zsh/.zshrc`:** `zsh-syntax-highlighting` comes after `zsh-autosuggestions` and after each new plugin that adds ZLE widgets. `zsh-completions` is not in `plugins`: its `src` folder goes into `fpath` before `source $ZSH/oh-my-zsh.sh`. As a plugin, it adds the folder after `compinit`, and its completions do not load.
- **`zsh/.zshrc` sets `TERM=xterm-256color`** in its environment block. This replaces the `TERM` that the terminal gives, also Rex's `xterm-rex` after `rex terminfo setup`.
- **PATH order:** `zsh/.zshrc` loads `brew shellenv` first, so the entries added later (fnm's Node, rustup, Bun) come before `/opt/homebrew/bin`. The `rex-app` cask links the `rex` command into `/opt/homebrew/bin`, so no PATH line is necessary. (The `rex` formula is a different tool.)

### Other configs

- **Rex's `require` looks beside `~/.config/rex/init.lua`,** the link, not the repo file. So `require("local")` finds `~/.config/rex/local.lua`. `init.lua` ignores only the "module local not found" error, so an error in `local.lua` is still reported. The local block stays last: an error in `local.lua` stops the lines after it.
- **Rex keeps its theme, font and window settings in its Settings window** (defaults domain `com.superlogical.rex`), not in `init.lua`. Only `init.lua` is linked: `~/.config/rex` also holds files that Rex writes itself.
- **Zed has no include file,** so all of `zed/settings.json` is shared. Keep private and machine-specific values (paths with a user name, accounts, keys, internal URLs) out of it.
- **`ardia/config.json` has only the Ardia settings that differ from the defaults.** Ardia reads the file at launch and when it changes, and never writes it. Only this file is linked: `~/.config/ardia` also holds files that Ardia writes itself (the CLI in `plugins/`, the schemas). `ardia call settings.get` and `ardia call settings.schema` give the current values and the defaults. Settings that grant control or send data (`cliControl`, custom search URLs, page engines) cannot go into the file. `ardia config check` checks the file.
- **Kiri writes its own files in `~/.kiri`.** The repo links none of them. `install_kiri_resources` changes only `cpus` and `memory_mib` in `~/.kiri/vm.json`, because the Kiri app writes the same file. Kiri reads it at the next VM start. A restart stops the running containers, so `install.sh` only prints `kiri engine restart`. `kiri setup` without `--no-profiles` adds PATH lines to `~/.zshrc`, which is a link into the repo: `zsh/.zshrc` adds `~/.kiri/bin` itself.
- **Atuin and Starship files have only the keys that differ from the defaults.** The Atuin history, key and session files (`~/.local/share/atuin`) never go into the repo.
- **`macos/defaults.sh` lists only keys that were set** on the Mac where the list was made, at their values. A key that is not set uses the macOS default, and a write would change the Mac. The format has no `-currentHost` keys. `defaults read` prints a bool as 1 or 0, and floats compare as numbers (`macos_setting_matches`).
- **Tool installers can change tracked files.** Some installers append lines to `~/.zshrc`, which is a link into the repo. recon check 10 reports uncommitted tracked changes and changes nothing. Look at the change with `git diff HEAD -- <file>` first: it can also hold your own edits. Move the tool lines into the local layer, then remove them from the repo file.

## Conventions

- Shell scripts use `set -euo pipefail` and the `print_status` / `print_success` / `print_warning` / `print_error` helpers of `lib/common.sh`, not raw `echo`.
- Each `homebrew/<group>.Brewfile` starts with a one-line description (the setup question shows it), then the `tap` lines of the group, then sections under comment headers (`# programming languages`, `# tooling`, `# apps`, `# fonts`). The comments start at column 41; align them with spaces.
- Tracked files contain no real names, e-mail addresses, IDs, internal URLs or `/Users/<name>` paths. Use placeholders such as `you@work.example`. This applies most to `local/*.example`, `zed/settings.json` and the docs.
- Docs use short, plain English sentences. Tables in `README.md` have three columns at most.
