# Indicating remote SSH sessions with terminal color

_Research date: 2026-09-01 — implemented in `bash/.config/shell/ssh-theme.sh` (symlinked into `omarchy/.config/shell/`) and `windows/powershell/Microsoft.PowerShell_profile.ps1`._

## Recommendation

Add a **local shell wrapper around interactive `ssh`**. Immediately before invoking the real OpenSSH client, the wrapper should send terminal escape sequences that select a conspicuous remote-session foreground, background, and cursor color. In a `finally`/post-command path, it should send the corresponding reset sequences.

This is the best default for this repository because it:

- works when the same `ssh` command is used for different hosts;
- restores the local appearance after normal exit, failed authentication, and most interrupts;
- requires no changes on remote machines;
- can be implemented consistently in Bash, Zsh, and PowerShell; and
- fits the existing shared Unix shell module and linked PowerShell profile structure.

For Windows Terminal users who want an entirely different named color scheme rather than a background tint, also provide an optional command that opens SSH in a **new Windows Terminal tab** with `wt new-tab --colorScheme ... --tabColor ...`. Named scheme selection is exposed when creating a tab, not as a general way to mutate the active tab.

## What terminals can change

### Portable xterm-style dynamic colors

The xterm control-sequence specification defines dynamic color resources:

- `OSC 10 ; color ST` — default text foreground;
- `OSC 11 ; color ST` — default text background;
- `OSC 12 ; color ST` — cursor color;
- `OSC 110 ST`, `OSC 111 ST`, and `OSC 112 ST` — reset those resources to terminal defaults.

An OSC sequence begins with `ESC ]` and can be terminated with `ESC \\` (ST). xterm distinguishes these dynamic defaults from the 16-color ANSI palette; changing the defaults is therefore a tint, not necessarily a complete replacement of every ANSI color. xterm also supports querying dynamic colors and push/pop palette extensions, but support for those extensions is less uniform than the basic set/reset operations.

Sources:

- [xterm Control Sequences: dynamic colors and OSC 10/11](https://invisible-island.net/xterm/ctlseqs/ctlseqs.html#h2-Operating-System-Commands)
- [xterm Control Sequences: XTPUSHCOLORS/XTPOPCOLORS](https://invisible-island.net/xterm/ctlseqs/ctlseqs.html#h2-Functions-using-CSI-_-ordered-by-the-final-character_s_)
- [kitty color stack](https://sw.kovidgoyal.net/kitty/color-stack/) documents kitty's push/pop extension and its support for xterm's later palette-stack form.

### Windows Terminal

Windows Terminal's terminal engine implements xterm resource mappings for resources 10 (default foreground), 11 (default background), and 12 (cursor), accepts OSC 10/11/12 set and query operations, and handles OSC 110/111/112 as resets to user-provided defaults. This is visible in Microsoft's terminal parser and dispatch implementation.

Windows Terminal also supports named `colorScheme` and `tabColor` settings per profile. Its command-line interface can override both when creating a `new-tab` or `split-pane`. This is the cleanest way to obtain a complete named scheme, but it creates a new terminal surface rather than changing the current shell's active profile in place.

Sources:

- [Microsoft Terminal parser: OSC 10/11/12 and reset handling](https://github.com/microsoft/terminal/blob/feee5fe6258e775590f7a3d12f1d65be2636dd4f/src/terminal/parser/OutputStateMachineEngine.cpp#L763-L865)
- [Microsoft Terminal dispatch: xterm resource mappings](https://github.com/microsoft/terminal/blob/feee5fe6258e775590f7a3d12f1d65be2636dd4f/src/terminal/adapter/adaptDispatch.cpp#L21-L38)
- [Microsoft Terminal dispatch: set, query, and restore resource colors](https://github.com/microsoft/terminal/blob/feee5fe6258e775590f7a3d12f1d65be2636dd4f/src/terminal/adapter/adaptDispatch.cpp#L3376-L3438)
- [Windows Terminal profile appearance: `colorScheme`](https://learn.microsoft.com/windows/terminal/customize-settings/profile-appearance#color-scheme)
- [Windows Terminal command-line arguments: `new-tab`, `--tabColor`, and `--colorScheme`](https://learn.microsoft.com/windows/terminal/command-line-arguments#new-tab-command)
- [Windows Terminal tab title behavior](https://learn.microsoft.com/windows/terminal/tutorials/tab-title)

### iTerm2 and kitty

iTerm2 has proprietary operations for changing the active session profile (`OSC 1337;SetProfile=...`) and individual session colors (`OSC 1337;SetColors=...`). These can provide a complete profile switch but should be a terminal-specific enhancement, not the cross-terminal baseline.

Kitty supports dynamic colors and color stack operations. A kitty-specific push before SSH and pop afterward can preserve runtime modifications more exactly than resetting to configured defaults, but it is likewise an optional enhancement.

Sources:

- [iTerm2 proprietary escape codes: Change profile and SetColors](https://iterm2.com/documentation-escape-codes.html)
- [kitty color stack](https://sw.kovidgoyal.net/kitty/color-stack/)

## Why the wrapper belongs on the local side

OpenSSH's `LocalCommand` runs a local command after a successful connection, but only when `PermitLocalCommand` is enabled. It does not provide a paired post-disconnect command, so it cannot guarantee restoration. `RemoteCommand` executes on the remote side and changes normal command/login-shell behavior, so it is also the wrong lifecycle hook.

A remote `.bashrc`/`.zshrc` can detect `SSH_CONNECTION`, set colors, and trap shell exit to reset them. That is useful when the client dotfiles cannot be changed, but it has disadvantages here: every remote must be configured, non-shell SSH commands need careful exclusion, and an abrupt transport failure can prevent the remote exit trap from writing its reset sequence. A local wrapper regains control whenever the local `ssh` process returns and can reset the terminal then.

Sources:

- [OpenSSH `ssh_config(5)`: `LocalCommand`, `PermitLocalCommand`, and `RemoteCommand`](https://man.openbsd.org/ssh_config.5)
- [OpenSSH `ssh(1)`: command execution and interactive escape behavior](https://man.openbsd.org/ssh.1)

## Proposed repository integration

### 1. Shared Unix module

Create `bash/.config/shell/ssh-theme.sh`, alongside the existing shared `mise-activate.sh`. Since the `bash` Stow package already maps this directory to `~/.config/shell/`, no bootstrap module or `STOW_DIRS` change is needed.

Source it from both:

- `bash/.bashrc`
- `zsh/.zshrc`

The module should:

1. load only for an interactive terminal (`-t 1`);
2. define an `ssh()` function that calls `command ssh "$@"` to avoid recursion;
3. apply OSC 10/11/12 immediately before the call;
4. always issue OSC 110/111/112 after the call;
5. preserve the OpenSSH exit status; and
6. allow opt-out/configuration via environment variables.

Suggested interface:

```sh
SSH_THEME_ENABLED=1
SSH_THEME_FOREGROUND='#f8e7e7'
SSH_THEME_BACKGROUND='#2b161b'
SSH_THEME_CURSOR='#ff6b6b'
```

Illustrative lifecycle (not production-ready validation/error handling):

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

The implementation should validate configured colors as `#RRGGBB` before embedding them in an OSC sequence. Static validated values avoid accidental control-sequence injection through configuration.

Do not apply the wrapper to `scp`, `sftp`, Git's SSH transport, or noninteractive scripts: those do not represent a human remote terminal session and changing terminal state would be surprising.

### 2. PowerShell equivalent

Add an `ssh` function to `windows/powershell/Microsoft.PowerShell_profile.ps1`. Resolve `ssh.exe` explicitly with `Get-Command -CommandType Application`, write the same OSC sequences with `[Console]::Write(...)`, invoke the executable in a `try`, and reset in `finally`. Preserve `$LASTEXITCODE` after writing the reset.

The existing `bootstrap.ps1` already links this profile, so no installer change is needed.

### 3. Optional Windows Terminal full-scheme command

For users who prefer a complete separate scheme, document or add a differently named helper such as `ssh-tab` rather than changing normal `ssh` semantics:

```powershell
wt -w 0 new-tab `
  --colorScheme "Remote Session" `
  --tabColor "#c50f1f" `
  --title "SSH: server.example.com" `
  ssh server.example.com
```

This requires a `Remote Session` scheme in Windows Terminal settings. The repository currently does not manage Windows Terminal `settings.json`, so automatic scheme installation should be a separate opt-in change; overwriting that user-owned file from bootstrap would be too invasive. A tab-only indicator can omit the custom scheme and use only `--tabColor`.

### 4. Documentation

Add the environment variables and defaults to `docs/guide/configuration.md`, mention the behavior in `README.md`, and include a troubleshooting note for unsupported terminals and tmux.

## tmux caveat

This repository deliberately has `allow-passthrough off` in `tmux/.tmux.conf` to prevent OSC responses from leaking into prompts. Escape sequences emitted by a shell running inside tmux therefore should not be assumed to reach or mutate the outer terminal consistently. Do **not** enable unrestricted passthrough merely for this feature; it would reverse an intentional reliability safeguard.

Recommended behavior:

- initially disable the OSC theme wrapper when `$TMUX` is set, and use a conspicuous tmux status/pane-border indicator as a separate enhancement; or
- experimentally verify tmux's handling of OSC 10/11/12 on each supported platform before allowing it.

Note that a tmux server started on a remote host can directly style its own status line based on `SSH_CONNECTION`, but that is distinct from wrapping local `ssh` inside a local tmux session.

## Failure modes and mitigations

| Failure mode | Mitigation |
|---|---|
| Terminal ignores OSC 10/11/12 | No functional harm; document supported terminals and retain prompt/hostname cues. |
| Existing scrollback keeps old cell backgrounds | Clear only if explicitly desired; avoid an automatic `clear`, which destroys context. New/default-painted areas will use the new background. |
| User already changed dynamic colors at runtime | Basic reset returns configured terminal defaults, not necessarily the prior runtime value. Add terminal-specific push/pop later if this matters. |
| `ssh` is killed and the parent shell also dies | No post-command code can run. A new terminal session starts from configured defaults. |
| Nested SSH from a remote host | Only machines with this dotfiles wrapper apply another theme. Consider progressively different colors later, but keep the first version deterministic. |
| Local tmux session | Skip OSC initially; add a tmux-specific status indicator instead. |
| Script expects the real executable path | Functions affect interactive shell command lookup only; scripts should invoke OpenSSH normally. |

## Verification plan

1. In Bash, Zsh, and PowerShell, test successful login and normal `exit`.
2. Test failed DNS lookup, refused connection, and failed authentication; all must restore colors and preserve the original `ssh` exit code.
3. Test `Ctrl+C` during connection and `~.` during an established PTY session.
4. Verify opt-out and all three color overrides.
5. Verify `ssh -V` and noninteractive `ssh host command`; decide whether the implementation should theme only when standard input/output are TTYs.
6. Test at least Windows Terminal, one Linux terminal emulator, and macOS Terminal/iTerm2 where available.
7. Test inside the repository's tmux configuration and confirm the wrapper safely skips rather than leaking raw OSC text.
8. Run `shellcheck` on the shared module and touched shell startup files, plus PSScriptAnalyzer on the PowerShell profile.

## Decision summary

Implement the same-tab, local wrapper first using OSC 10/11/12 plus 110/111/112. It is small, reversible, and compatible with the repository's Bash/Zsh/PowerShell setup. Treat full named-profile switching (Windows Terminal/iTerm2) and tmux status integration as optional follow-ups rather than making the baseline terminal-specific or weakening tmux's current OSC safeguards.
