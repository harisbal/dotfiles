# Dotfiles

Personal config, laid out as [GNU Stow](https://www.gnu.org/software/stow/) packages (each top-level
folder mirrors `$HOME`). This is a **non-Nix mirror** of my NixOS setup, so I can move to another distro
(Arch/Fedora/Debian/...) without rebuilding it from scratch. The source of truth while I'm on NixOS is the private
`nixos-config` repo (`home/*.nix`); the files here were generated from it (waybar JSON/CSS straight from the
evaluated config, the Hyprland Lua verbatim). Last synced from `nixos-config` at `4c75ac5` (2026-12-10); re-sync
by hand when the Nix config changes, since nothing automates it.

```sh
git clone https://github.com/harisbal/dotfiles ~/dotfiles && cd ~/dotfiles
stow --no-folding hypr waybar swayosd ghostty bin kitty fish tmux nvim git npm starship claude

# per machine: copy one hostcfg/<name>/.config/hypr/host.lua into place (scale, laptop lid, brightness)
stow -d hostcfg -t ~ --no-folding ubuntu     # or desktop / laptop; edit it for your machine
```

On **Ubuntu 26.04** (Hyprland >= 0.55 is not packaged): `packages.tsv` lists the apt packages and
`scripts/build-hyprland.sh` builds Hyprland and its libraries from source (`PREFIX=/usr/local` by default,
sudo is used when needed; also builds hyprland-guiutils). Run it before stowing. Use `stow --no-folding`
for `hypr` so `host.lua` can sit beside the shared files. The full Ubuntu bootstrap (`install.sh`, login
sessions, systemd user units) lives in `nixos-config`; this repo only carries the stow packages.

| package | what | notes |
|---|---|---|
| `hypr` | Hyprland (`hyprland.lua`), hypridle, hyprpaper, wallpaper; per-machine `host.lua` from `hostcfg/` | needs Hyprland >= 0.55 (Lua config). `SUPER+SHIFT+C` renumbers non-empty workspaces to 1..n. Closing the lid turns `eDP-1` off while an external monitor is connected |
| `bin` | `compact-workspaces` (`SUPER+SHIFT+C`), `yk-askpass` (needs `zenity`) | `~/.local/bin` must be on `PATH` |
| `waybar` | top bar, transopt.io teal + orange; bluetooth module opens blueman | font: MesloLGS Nerd Font |
| `swayosd` | volume/brightness popup style (`~/.config/swayosd/style.css`) | `swayosd-server` is started from `hyprland.lua` |
| `ghostty`, `kitty` | terminals, Catppuccin Mocha, 0.92 opacity | |
| `fish` | config + `cc` (persistent Claude tmux session), `gws-*` | |
| `tmux` | prefix `C-s`, TPM plugins (auto-installs TPM) | `prefix + I` installs plugins |
| `nvim` | lazy.nvim, native LSP, telescope, oil, blink.cmp, ... | Neovim >= 0.11 |
| `claude` | Claude Code status line script (`~/.claude/statusline.sh`, needs `jq`) | add `"statusLine": {"type": "command", "command": "bash ~/.claude/statusline.sh"}` to `~/.claude/settings.json` by hand (Claude rewrites that file, so it isn't stowed) |
| `git`, `npm`, `starship` | git identity + gh credential helper, npm global prefix, prompt | run `gh auth login` once |

## Packages to install (what NixOS provided)

- **Desktop:** hyprland, hyprlock, hypridle, hyprpaper, hyprpolkitagent, hyprshot, waybar, wofi, dunst, swappy, grim,
  slurp, wl-clipboard, cliphist, brightnessctl, playerctl, wlogout, pavucontrol, network-manager-applet, swayosd, blueman (+ bluez, bluetooth service enabled), dolphin
- **Shell/CLI:** fish, starship, zoxide, fzf, eza, bat, direnv, tmux, git, gh, jq, ripgrep, fd, lazygit, uv, ghostty, kitty
- **Neovim tooling** (Mason or the distro): lua-language-server, pyright, ruff, rust-analyzer (via rustup),
  typescript-language-server, vscode-langservers-extracted, marksman, taplo, yaml-language-server,
  bash-language-server, stylua, shfmt, prettier (add `nil` + `nixpkgs-fmt` only if you still write Nix)
- **Fonts:** MesloLGS Nerd Font

## Not mirrored

System-level settings (users, networking, Tailscale, Docker, NVIDIA, SDDM, UWSM session), the systemd timers
(`ibkr-daily`, `diavgeiaplus`, which need a secrets env file), and the laptop/desktop host configs. Those stay in
`nixos-config`. Without UWSM, start Hyprland from your display manager or `Hyprland` on a TTY; the autostart
block at the bottom of `hyprland.lua` launches waybar, hyprpaper, hypridle, dunst, swayosd-server, the polkit agent, nm-applet and blueman-applet.
