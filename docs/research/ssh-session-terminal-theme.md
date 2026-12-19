# Indicating remote SSH sessions with terminal color

_Research date: 2026-09-01. Implemented in `bash/.config/shell/ssh-theme.sh` (sourced by `bash/.config/shell/common.sh` and symlinked into `omarchy/.config/shell/` for `personal.sh`) and `windows/powershell/Microsoft.PowerShell_profile.ps1`._

## Recommendation

Add a local shell wrapper around interactive `ssh`. Immediately before invoking the real OpenSSH client, the wrapper sends terminal escape sequences that select a distinct remote-session foreground, background, and cursor color. After `ssh` exits (or in a `finally` block), it sends the matching reset sequences.

This approach fits this repository because it:

- works when the same `ssh` command connects to different hosts;
- restores the local appearance after normal exit, failed authentication, and most interrupts;
- requires no changes on remote machines;
- works consistently across Bash, Zsh, and PowerShell; and
- fits the shared Unix shell layer and linked PowerShell profile.

For Windows Terminal users who want a full named color scheme instead of a tint, provide an optional helper that opens SSH in a new Windows Terminal tab with `wt new-tab --colorScheme ... --tabColor ...`. Windows Terminal exposes named scheme overrides when creating a tab, not as an in-place change to the active tab.

## What terminals can change

### Portable xterm-style dynamic colors

The xterm control-sequence specification defines dynamic color resources:

- `OSC 10 ; color ST`: default text foreground;
- `OSC 11 ; color ST`: default text background;
- `OSC 12 ; color ST`: cursor color;
- `OSC 110 ST`, `OSC 111 ST`, and `OSC 112 ST`: reset those resources to terminal defaults.

An OSC sequence starts with `ESC ]` and ends with `ESC \` (ST). xterm separates these dynamic defaults from the 16-color ANSI palette, so changing them tints the terminal without replacing every ANSI color. xterm also supports querying dynamic colors and palette stack push and pop operations, but support for those extensions varies more than basic set and reset sequences.

Sources:

- [xterm Control Sequences: dynamic colors and OSC 10/11](https://invisible-island.net/xterm/ctlseqs/ctlseqs.html#h2-Operating-System-Commands)
- [xterm Control Sequences: XTPUSHCOLORS and XTPOPCOLORS](https://invisible-island.net/xterm/ctlseqs/ctlseqs.html#h2-Functions-using-CSI-_-ordered-by-the-final-character_s_)
- [kitty color stack](https://sw.kovidgoyal.net/kitty/color-stack/)

### Windows Terminal

Windows Terminal maps xterm resources 10 (default foreground), 11 (default background), and 12 (cursor), supports OSC 10, 11, and 12 set and query operations, and handles OSC 110, 111, and 112 as resets to user-configured defaults.

Windows Terminal also supports named `colorScheme` and `tabColor` settings per profile and allows overriding both on `new-tab` or `split-pane`. This gives a complete named scheme, at the cost of opening a new tab or pane rather than tinting the current one.

Sources:

- [Microsoft Terminal parser: OSC 10/11/12 and reset handling](https://github.com/microsoft/terminal/blob/feee5fe6258e775590f7a3d12f1d65be2636dd4f/src/terminal/parser/OutputStateMachineEngine.cpp#L763-L865)
- [Microsoft Terminal dispatch: xterm resource mappings](https://github.com/microsoft/terminal/blob/feee5fe6258e775590f7a3d12f1d65be2636dd4f/src/terminal/adapter/adaptDispatch.cpp#L21-L38)
- [Microsoft Terminal dispatch: set, query, and restore resource colors](https://github.com/microsoft/terminal/blob/feee5fe6258e775590f7a3d12f1d65be2636dd4f/src/terminal/adapter/adaptDispatch.cpp#L3376-L3438)
- [Windows Terminal profile appearance: `colorScheme`](https://learn.microsoft.com/windows/terminal/customize-settings/profile-appearance#color-scheme)
- [Windows Terminal command-line arguments: `new-tab`, `--tabColor`, and `--colorScheme`](https://learn.microsoft.com/windows/terminal/command-line-arguments#new-tab-command)
- [Windows Terminal tab title behavior](https://learn.microsoft.com/windows/terminal/tutorials/tab-title)

### iTerm2 and kitty

iTerm2 provides proprietary sequences for changing the active session profile (`OSC 1337;SetProfile=...`) and session colors (`OSC 1337;SetColors=...`). These allow a full profile switch, but they are terminal-specific and belong as optional enhancements rather than the baseline.

kitty supports dynamic colors and color stack push and pop operations. Pushing colors before SSH and popping them afterward preserves runtime changes more accurately than resetting to configured defaults, but it is also terminal-specific.

Sources:

- [iTerm2 proprietary escape codes: Change profile and SetColors](https://iterm2.com/documentation-escape-codes.html)
- [kitty color stack](https://sw.kovidgoyal.net/kitty/color-stack/)

## Why the wrapper belongs on the local side

OpenSSH's `LocalCommand` runs after a connection succeeds, requires `PermitLocalCommand`, and has no paired post-disconnect hook to restore colors. `RemoteCommand` runs on the remote host and changes default login shell behavior, making it the wrong lifecycle hook.

A remote `.bashrc` or `.zshrc` can check `SSH_CONNECTION`, set colors, and trap shell exit to reset them. That approach requires configuring every remote host, excluding non-shell SSH commands, and accepting stuck colors when the network drops before the remote trap runs. A local wrapper regains control whenever the local `ssh` process exits and resets the terminal locally.

Sources:

- [OpenSSH `ssh_config(5)`: `LocalCommand`, `PermitLocalCommand`, and `RemoteCommand`](https://man.openbsd.org/ssh_config.5)
- [OpenSSH `ssh(1)`: command execution and interactive escape behavior](https://man.openbsd.org/ssh.1)

## Repository integration

### 1. Shared Unix module

`bash/.config/shell/ssh-theme.sh` lives next to `mise-activate.sh` and `functions.sh` inside the `bash` Stow package, and is symlinked into `omarchy/.config/shell/ssh-theme.sh`. No new Stow package is needed.

It is sourced by:

- `bash/.config/shell/common.sh` (shared by default Bash and Zsh);
- `omarchy/.config/shell/personal.sh` (wrapping Omarchy's own `ssh` helper so reconnect and cleanup keep working).

The module:

1. checks for interactive TTYs (`-t 0` and `-t 1`), no active `$TMUX`, and skips quick flags (`-V`, `-G`, `-O`);
2. defines an `ssh()` function that calls `command ssh "$@"` (or Omarchy's saved `ssh` function);
3. applies OSC 10, 11, and 12 immediately before invoking `ssh`;
4. issues OSC 110, 111, and 112 after `ssh` exits, including on `INT` and `TERM` traps;
5. preserves the OpenSSH exit status; and
6. supports opt-out and `#RRGGBB` overrides through environment variables.

Configuration interface:

```sh
SSH_THEME_ENABLED=1
SSH_THEME_FOREGROUND='#f8e7e7'
SSH_THEME_BACKGROUND='#2b161b'
SSH_THEME_CURSOR='#ff6b6b'
```

Illustrative lifecycle (production validation and trap handling live in `bash/.config/shell/ssh-theme.sh`):

```sh
ssh() {
	[ "${SSH_THEME_ENABLED:-1}" = 0 ] && command ssh "$@" && return

	printf '\033]10;%s\033\\\033]11;%s\033\\\033]12;%s\033\\' \
		"${SSH_THEME_FOREGROUND:-#f8e7e7}" \
		"${SSH_THEME_BACKGROUND:-#2b161b}" \
		"${SSH_THEME_CURSOR:-#ff6b6b}"

	command ssh "$@"
	local status=$?
	printf '\033]110\033\\\033]111\033\\\033]112\033\\'
	return "$status"
}
```

The implementation validates configured colors against `^#[0-9A-Fa-f]{6}$` before emitting them so invalid configuration cannot inject control sequences.

The wrapper does not affect `scp`, `sftp`, Git's SSH transport, or non-interactive scripts.

### 2. PowerShell equivalent

`windows/powershell/Microsoft.PowerShell_profile.ps1` defines an `ssh` function that resolves `ssh.exe` with `Get-Command -CommandType Application`, writes the same OSC sequences with `[Console]::Write(...)`, invokes `ssh.exe` inside `try`, and resets colors in `finally`.

### 3. Optional Windows Terminal full-scheme command

Users who prefer a full color scheme can add a separate helper such as `ssh-tab` instead of changing default `ssh` behavior:

```powershell
wt -w 0 new-tab `
	--colorScheme "Remote Session" `
	--tabColor "#c50f1f" `
	--title "SSH: server.example.com" `
	ssh server.example.com
```

This requires a `Remote Session` scheme in Windows Terminal `settings.json`, which this repository does not manage. A tab-only indicator can omit `--colorScheme` and pass only `--tabColor`.

### 4. Documentation

The environment variables and defaults are documented in `docs/guide/configuration.md` and `README.md`.

## tmux caveat

`tmux/.tmux.conf` keeps `allow-passthrough off` so OSC responses do not leak into prompts. Escape sequences written by a shell inside tmux cannot reliably mutate the outer terminal. Do not enable unrestricted passthrough for this feature.

The wrapper skips OSC tinting whenever `$TMUX` is set. A tmux status-line or pane-border indicator can be added separately if needed.

## Failure modes and mitigations

| Failure mode | Mitigation |
|--------------|------------|
| Terminal ignores OSC 10, 11, and 12 | No functional impact. Prompt and hostname indicators still work. |
| Existing scrollback keeps prior cell backgrounds | Do not run `clear` automatically, since clearing removes scrollback context. Newly painted cells use the remote background. |
| User changed dynamic colors at runtime before SSH | Reset restores configured terminal defaults rather than prior runtime colors. |
| Both `ssh` and the parent shell die abruptly | Post-command code cannot run. A new terminal starts with configured defaults. |
| Nested SSH from a remote host | Only hosts using this wrapper emit another tint. |
| Local tmux session | Wrapper skips OSC when `$TMUX` is set. |
| Script expects the real `ssh` binary | Shell functions affect interactive lookups only. Scripts invoke OpenSSH directly. |

## Verification checklist

1. In Bash, Zsh, and PowerShell, test a normal login and `exit`.
2. Test failed DNS lookup, refused connection, and failed authentication. All must restore colors and preserve the original exit code.
3. Test `Ctrl+C` while connecting and `~.` during an active session.
4. Verify `SSH_THEME_ENABLED=0` and all three color overrides.
5. Verify `ssh -V`, `ssh -G`, `ssh -O`, and piped or non-interactive `ssh` skip tinting.
6. Test in Windows Terminal, a Linux terminal emulator, and macOS Terminal or iTerm2.
7. Test inside tmux and confirm no raw OSC text leaks.
8. Run `just lint` and PSScriptAnalyzer.

## Decision summary

Use a same-tab local wrapper with OSC 10, 11, and 12 plus OSC 110, 111, and 112 resets. It is small, reversible, and works across Bash, Zsh, and PowerShell without loosening tmux's `allow-passthrough off` safeguard.
