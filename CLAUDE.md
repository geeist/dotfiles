# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository purpose

Personal macOS dotfiles for zsh, Ghostty terminal, and Homebrew. There is no build, test, or CI — the commands are the installer and the read-only `recon`.

## Common commands

- Install (or sync) everything: `./install.sh` — runnable from any cwd; idempotent, safe to re-run. On the first run it asks for the package groups, git identities and macOS settings and writes `~/.config/dotfiles/machine.conf`. At the end it runs `./recon`. It returns 0 also when `recon` finds differences.
- Compare this Mac with the repo and the machine file: `./recon` (read-only; about 8 s) or `./recon --quick` (skips the two `brew bundle` checks; less than 1 s). One line per difference with a fix hint, then a summary line. Exit 0 in sync, 1 differences, 2 usage error, 3 `recon` itself failed.
- Ask the machine questions again: `./install.sh --setup` — the current values are the defaults; the old file is kept as `machine.conf.bak.<epoch>`. Needs a terminal.
- Apply Brewfile removals: `./install.sh --cleanup` — runs `brew bundle cleanup --force`, uninstalling any brew/cask that is in no Brewfile of this Mac.
- Run only the git step (no Homebrew, nothing else changes), from the repo folder: `/bin/bash -c 'source ./install.sh; install_git_config; install_git_identities'`. Use `;`, not `&&`: in an `&&` list, `set -e` does not stop at an error.
- Reload shell after editing `zsh/.zshrc`: `reload` (alias for `source ~/.zshrc`).
- Add a Homebrew package: add it to the right `homebrew/<group>.Brewfile`, then `./install.sh`.

## Architecture

`install.sh` is the orchestrator. It sources `lib/common.sh`: the `print_*` helpers, the machine file reads (`machine_get`, `machine_groups`, `machine_identities`, ...), `brewfiles` and the git renders (`render_git_identity`, `render_git_identity_label`, `render_allowed_signers`, `git_identity_problems`). The lib has no side effects, so other scripts can source it too. `install.sh` runs `main` only when it is executed: a shell that sources it gets only the functions, so one step can run alone (see Common commands). After a `preflight` (macOS + `git` checks) `install.sh` runs: `machine_setup` (the questions; only when the machine file is missing, or with `--setup`) → `require_brew` (prints the Homebrew install command and stops when `brew` is missing) → `install_local_files` → `brew_sync` (one `brew bundle install --file=-` on the `brewfiles` text; with `--cleanup` then `brew_cleanup`) → `install_docker_plugins` → `install_colima_resources` → `install_fnm_node` → `install_oh_my_zsh` → `install_zsh_plugins` → `install_zsh_config` → `install_aliases` → `install_git_config` (links only) → `install_git_identities` → `install_ghostty_config` → `install_zed_config` → `install_atuin_config` → `install_starship_config` → `install_macos_defaults` (only with `macos.defaults = true`) → `run_recon`. The local-layer stubs come first, so `~/.gitconfig` exists before any tool runs `git config --global`. Plugins (and the fnm-managed Node LTS) land before `.zshrc` so a shell opened mid-install never references missing plugins or runtimes.

Configs are **symlinked**, not copied — the repo is the source of truth. Editing `zsh/.zshrc` (or any other tracked config) takes effect in new shells immediately, no re-install needed:

- `zsh/.zshrc` → `~/.zshrc`
- `zsh/aliases.sh` → `~/.config/zsh/aliases.sh` (path `.zshrc` already sources)
- `ghostty/config` → `~/.config/ghostty/config`. Its last line loads `~/.config/ghostty/config.local` (optional).
- `zed/settings.json` → `~/.config/zed/settings.json` (`install_zed_config`). Zed has no include file, so the whole file is shared: keep private and machine-specific values (paths with a user name, accounts, keys, internal URLs) out of it. `themes/` (empty) and `prompts/` (Zed's database) stay out of the repo.
- `atuin/config.toml` → `~/.config/atuin/config.toml`. Only the keys that are different from the Atuin defaults, with a link to the Atuin docs. The history database and the key and session files (`~/.local/share/atuin`) never go into the repo.
- `starship/starship.toml` → `~/.config/starship.toml`. The default prompt; only `command_timeout = 1000`, because `git_status` in a large repo takes about 500 ms (the default timeout).
- `git/config` → `~/.config/git/config` (XDG path; git reads it first, then `~/.gitconfig` from the local layer). Generic — no identity and no folder path. It only includes `~/.config/git/identity`, which `install.sh` generates. Folder identities go into the machine file, never into `git/config` or `~/.gitconfig`.
- `git/ignore` → `~/.config/git/ignore` (git's default `core.excludesfile`)
- Oh My Zsh plugins (`zsh-autosuggestions`, `zsh-syntax-highlighting`, `zsh-completions`) are `git clone`d into `$ZSH_CUSTOM/plugins/` and `git pull --ff-only` on re-run.

**Untracked, generated** (kept out of the repo because they contain identity or per-machine secrets):

- `~/.config/dotfiles/machine.conf` — the machine file (git-config format), written by `machine_setup` from the answers. Keys: `packages.group`, `git.default`, `git.sign`, `identity.<label>.{name,email,signingKey,sshKey,folder}`, `macos.defaults`, optional `colima.cpu` / `colima.memory`. `local/machine.conf.example` shows all of them. Without a terminal and without this file, `install.sh` stops and points to the example.

- **Generated git files** — `install_git_identities` writes them on each run from the `identity` keys, with line 1 `# Generated by install.sh from ~/.config/dotfiles/machine.conf. Do not edit.`:
  - `~/.config/git/identity` — the `[user]` block of the default identity (`git.default`), the SSH signing block (when `git.sign` is true), then one `[includeIf "gitdir:<folder>"]` → `identity.<label>` rule for each folder of each other identity.
  - `~/.config/git/identity.<label>` — one per non-default identity: only its `[user]` keys that are set, plus `core.sshCommand = ssh -i <sshKey> -o IdentitiesOnly=yes` when `sshKey` is set.
  - `~/.config/git/allowed_signers` — one `<email> <type> <key>` line per identity, from its signing key (own `signingKey`, else the default identity's, else `~/.ssh/id_ed25519.pub`). Not written when `git.sign` is false.
- **SSH keys** — `install_git_identities` runs `ssh-keygen -t ed25519` (interactive passphrase) for each signing key and `sshKey` whose pair is missing, and prints the upload hint only for a new key. It never touches an existing key.
- **Local layer** — `~/.zshrc.local`, `~/.gitconfig`, `~/.config/ghostty/config.local`, `~/.config/homebrew/Brewfile.local`. `install_local_files` copies each from its commented template in `local/*.example` (via `copy_if_missing`) **only when the target is missing**; it never changes an existing file. `~/.zshrc.work` is sourced the same way but has no template.

The first-run flow is therefore: `./install.sh` → answer the questions (name, e-mail, signing, folder identities) → it writes the machine file, generates the git files and the missing keys in the same run → upload each new `.pub` to the git host as auth + signing key. To change an identity later: edit the machine file (or `./install.sh --setup`), then run `./install.sh` or only the git step.

The `link_file` helper handles the symlink lifecycle: if the target already points at the right source it's a silent no-op; if a real file (or wrong-target symlink) is in the way, `backup_file` snapshots it as `<path>.bak.<epoch>` (using `cp -RP` to preserve symlinks) before replacing. Add new installs by calling `link_file "$SCRIPT_DIR/<src>" "<dst>"` from a new `install_*` function — don't reintroduce `cp -f`.

### recon

`recon` is a read-only executable in the repo root (`/bin/bash` 3.2, `set -euo pipefail`). It sources `lib/common.sh` and `macos/defaults.sh` (for the settings list) and makes 13 checks. Each difference is one line: area, the difference, `fix:` and a hint. The last line is the summary, `recon: in sync (13 checks)` or `recon: 3 differences (13 checks, 1 skipped)`.

| # | Area | Check | Fix hint |
| --- | --- | --- | --- |
| 1 | `machine` | The machine file exists and git can read it; `git_identity_problems`; each group has a Brewfile | `./install.sh --setup`, or edit the file |
| 2 | `link` | Each link of `link_pairs` points to its source (docker plugins only when installed) | `./install.sh` |
| 3 | `local` | The four local-layer files of `install_local_files` exist | `./install.sh` |
| 4 | `git` | `identity`, each `identity.<label>` and `allowed_signers` (only when `git.sign` is true) are byte-equal to the `render_*` text | `./install.sh` |
| 5 | `git` | A generated `identity.<label>` (line 1 is `GENERATED_LINE`) whose label is not in the machine file, or is the default | delete the file |
| 6 | `git` | `user.*` or `includeIf` in `~/.gitconfig` or `git/config` (key names only) | move it to the machine file |
| 7 | `key` | Each signing key (`.pub`) and each `sshKey` (private key) exists | `./install.sh`, or the path / `ssh-keygen -y` when one file of the pair exists |
| 8 | `zsh` | `~/.oh-my-zsh` and the three plugins exist | `./install.sh` |
| 9 | `backup` | `<link target>.bak.<epoch>` files | examine, then delete |
| 10 | `repo` | Tracked files with uncommitted changes (`git status --porcelain`) | move tool lines to the local layer, then `git restore` |
| 11 | `brew` | `brew bundle check --no-upgrade --verbose` on the `brewfiles` text: `missing: cask zed` | `./install.sh` |
| 12 | `brew` | `brew bundle cleanup` without `--force` on the same text: `extra: cask warp` | add it to a Brewfile, or `./install.sh --cleanup` |
| 13 | `macos` | Only with `macos.defaults = true`: each line of `macos_settings` has its value (`macos_setting_matches`, `defaults read` only) | `macos/defaults.sh`, or `./install.sh` |

- **Skips:** without a readable machine file, checks 4, 5, 7, 11, 12 and 13 do not run. With a problem of the git keys (check 1), check 4 does not run. Without `brew` on PATH, one `brew` line replaces checks 11 and 12. `--quick` skips 11 and 12 (`11 checks`). Check 13 has its number because it came later; it runs also with `--quick` (20 `defaults read` calls, about 0.1 s).
- **Exit 3:** an `EXIT` trap turns any stop by `set -e` into exit 3, so that an error never looks like "1: differences". `install.sh` (`run_recon`) returns 0 for exit 1 and only warns for any other code.
- **`diff_line` counts in the current shell.** Loops that call it read here-docs (`done <<EOF`), never a pipe: a pipe runs the loop in a subshell and loses the count.

### Non-obvious wiring

- **`.zshrc` expects the Ghostty CLI on PATH at `/Applications/Ghostty.app/Contents/MacOS`** and adds it explicitly. The `core` group installs Ghostty via `cask`, so this path assumes the cask install location.
- **Plugin order in `.zshrc` matters.** `zsh-syntax-highlighting` must be loaded last among the zsh-users plugins (Oh My Zsh convention); preserve the existing ordering when adding plugins.
- **Two TERM/COLORTERM exports exist** in `.zshrc` (Ghostty integration block and the env-vars block). They are redundant but harmless — don't "fix" by removing one without checking both blocks.
- **`ls`, `la`, `ll`, `tree` and `lt` are functions, not aliases** (`zsh/aliases.sh`). eza 0.23 reads file names from stdin when stdin is not a terminal, also without `--stdin`: an open stdin (the Claude Code Bash tool, a script) makes it wait forever, and an empty stdin lists nothing. The functions run eza only when `[[ -t 0 ]]`, else `command ls` or `command tree`. An alias cannot make this check, so do not turn them back into aliases. `--git` is not the cause.
- **Local overrides:** machine-specific, private or experimental items belong in the local layer, never in the repo. Each tool has one untracked file that loads after the repo config, so it wins: `.zshrc` sources `~/.zshrc.local` and `~/.zshrc.work` at the end if present; git reads `~/.gitconfig` natively after `~/.config/git/config`; `ghostty/config` ends with `config-file = ?~/.config/ghostty/config.local`; `install.sh` installs from `~/.config/homebrew/Brewfile.local`. `.gitignore` ignores `*.local` and `*.bak.*` as a guard.
- **`~/.gitconfig` must exist.** When it exists, `git config --global` writes into it; without it, git writes into `~/.config/git/config`, which is the tracked `git/config`.
- **The git renders print and never write.** `render_*` in `lib/common.sh` print the text to stdout, so `recon` can compare the same text with the files. `install_git_identities` writes a file only when the text changed, and only for the labels in the machine file: the file of a removed identity stays (`recon` check 5 reports it; delete it by hand). A file without the "Generated" line 1 (a hand-made one from the old setup) is replaced with a warning.
- **The `includeIf` rules come after `[user]` in the generated `identity`,** so the folder identities win. Git reads `~/.gitconfig` last, so a `[user]` key there would win everywhere: keep identities out of it.
- **`allowed_signers` order is the machine file order (default first).** When identities share a signing key, `git log --show-signature` names the first matching line, so a personal commit signed with the shared default key shows the work e-mail. The signature is still good. Only a separate `signingKey` per identity changes that; joining the e-mails on one line does not.
- **Ghostty's `config-file` uses `~`, not a relative path.** A relative path resolves next to the file that contains the line (the `~/.config/ghostty/config` symlink, in Ghostty 1.4); the `~` form does not depend on how Ghostty resolves the symlink.
- **Install, `recon` and `--cleanup` read the same `brewfiles` text via stdin** (`core`, the groups in the machine file, then `Brewfile.local`; `brewfiles | brew bundle ... --file=-`). Never point `brew bundle cleanup` at one group file alone: the packages of the other groups and the local packages would count as drift, and `--force` would uninstall them.
- **`recon` must stay read-only.** No `brew bundle install`, no `--force`, no `git restore`, no `ssh-keygen`, no file write. `brew bundle cleanup` without `--force` asks "proceed?" only when stdin and stdout are a terminal; in `recon` stdin is the Brewfile text and stdout is captured, so it only lists. Check 10 uses `git status` with `GIT_OPTIONAL_LOCKS=0`, not `git diff`: `git diff` can write `.git/index`.
- **`recon` keeps two lists in step with `install.sh`:** `link_pairs` / `link_targets` (the `link_file` calls) and the files of `check_local` (`install_local_files`). A new link or local file goes into both scripts.
- **`recon` prints no values.** Its lines name files, keys and labels, never an e-mail address or key material: its output goes to a terminal and can be pasted.
- **Keg-only formulae need `link: true`** when their commands must be on PATH (`postgresql@18` for `psql`). Without it, `brew bundle install` unlinks them.
- **A formula from a third-party tap needs trust on its `tap` line:** `tap "oven-sh/bun", trusted: { formula: "bun" }`. Homebrew loads a formula of a non-official tap only when the formula or its tap is trusted. `brew bundle install` applies the `trusted:` entries before it loads the other entries. `brew bundle cleanup --force` (`--cleanup`) sets the Homebrew trust store to the `trusted:` entries of the `brewfiles` text and removes all other trust, also trust from `brew trust`. A new formula from such a tap goes into the hash of its `tap` line. Trust the formula, not the whole tap.
- **The `dev` group can be off.** `install_docker_plugins` links a docker CLI plugin only when it is installed; `install_colima_resources` and `install_fnm_node` skip when their tool is missing. Colima uses `colima.cpu` / `colima.memory` from the machine file, else the repo defaults (8 CPU, 16 GB).
- **`install.sh`, `recon` and `lib/common.sh` run with `/bin/bash` 3.2.** No associative arrays, `mapfile`, `read -i` or `${x,,}`; under `set -u`, `"${a[@]}"` of an empty array fails. Use newline or space lists. The questions read stdin, so a loop over a list inside `machine_setup` reads that list from fd 3.
- **`macos/defaults.sh` holds the one settings list.** `macos_settings` prints `DOMAIN KEY TYPE VALUE` lines; `macos_apply` (only when the file is executed) and `recon` check 13 (it sources the file) read the same list, and both compare with `macos_setting_matches` (`defaults read` prints a bool as 1 or 0; floats compare as numbers). The list has only keys that were set on the Mac where it was made, at their values: a key that is not set uses the macOS default, and writing it would change the Mac. A new setting is one line with the current value. The format has no `-currentHost` keys. `machine_setup` asks for `macos.defaults` (default: the current value, else n), so `machine_keep_other_keys` skips that key.
- **Tracked-file changes are only reported.** Tool installers append to `~/.zshrc` and the git config, which are symlinks into the repo; `recon` check 10 lists uncommitted tracked changes and changes nothing.

### Conventions

- Shell scripts use `set -euo pipefail` and the colored `print_status` / `print_success` / `print_warning` / `print_error` helpers in `lib/common.sh`. Reuse them rather than raw `echo` when extending the installer.
- Each `homebrew/<group>.Brewfile` starts with a one-line description (`machine_setup` shows it), then the `tap` lines of that group, then sections by comment headers (`# programming languages`, `# tooling`, `# apps`, `# fonts`). Keep new entries in the right group and section. Align the comment column with spaces, not tabs.
- Local-layer templates in `local/` (and `local/machine.conf.example`) must contain no real names, e-mail addresses, IDs or `/Users/<name>` paths. A new tool's local file gets a `local/<name>.example` template and a `copy_if_missing` line in `install_local_files`.
