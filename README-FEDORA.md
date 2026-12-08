# Fedora Workstation setup

This branch reproduces my desktop on a **bare Fedora Workstation** install with a
single script, instead of NixOS + home-manager. The declarative Nix files are left
in place for reference but are not used here.

## Usage

On a fresh Fedora Workstation, logged in as your normal user:

```sh
git clone <this repo> ~/dotfiles
cd ~/dotfiles && git checkout fedora-workstation
./fedora-setup.sh
```

Re-running is safe — every step is idempotent.

## Desktop environment (GNOME vs KDE)

All GNOME-specific setup (gnome-tweaks/dconf-editor, removing unused GNOME apps,
shell extensions, and the full dconf of keybindings/theme/workspaces) lives in
**`fedora-gnome.sh`**. It is **disabled by default** (assumes KDE / non-GNOME) —
the main script has the source line commented out:

```sh
#source "$SCRIPT_DIR/fedora-gnome.sh"
```

On **GNOME**, uncomment that one line in `fedora-setup.sh`. Everything else
(packages, gaming, dev tools, dotfiles, services) is desktop-agnostic.
`fedora-gnome.sh` can also be run on its own.

## What it does

- **Repos:** RPM Fusion (free + nonfree), full Flathub (user), Docker CE, wezterm COPR.
- **Packages (dnf):** terminals/CLI (neovim, tmux, fzf, ripgrep, fd, fastfetch, cava,
  wezterm, ghostty…), GNOME tools + themes (gnome-tweaks, adw-gtk3, Papirus, fonts),
  dev (docker, docker-compose, rust/cargo, sqlite), hardware
  (ddcutil, solaar, playerctl), apps (firefox, chromium, vlc, qbittorrent, libreoffice),
  gaming (steam, steam-devices, gamemode, mangohud + 32-bit Vulkan).
- **Flatpaks:** Spotify, Discord, DBeaver, Bruno, Planify, gpu-screen-recorder,
  ProtonUp-Qt, Heroic Games Launcher.
- **Not in repos:** Claude Code (official installer), oh-my-posh, stylua,
  lua-language-server (upstream prebuilt), JetBrains Mono Nerd Font, latest GE-Proton.
  `ghostty` comes from the `scottames/ghostty` COPR (not in Fedora proper).
- **System:** groups (docker/i2c/input/dialout), i2c-dev + uinput modules, udev rules
  (ddcutil, Solaar, VIA/Vial), systemd-resolved with DNS-over-TLS + DNSSEC (Cloudflare),
  Docker + sshd enabled, timezone.
- **User:** symlinks `configs/*` into place, bashrc + oh-my-posh + PATH/env, git + ssh
  config, MangoHud config, xhost-local service, and a full `dconf load` of GNOME
  keybindings / theme / workspaces / extension settings.

## Manual steps after running

1. **Log out and back in** (or reboot) — for group membership, GNOME extensions and
   `environment.d` variables to take effect.
2. **Fortnite / EAC v2:** enable **Secure Boot** in UEFI firmware (required by EAC v2;
   Fedora's kernel is already signed). Verify with `bootctl status`. Launch Fortnite
   via **Heroic** with a recent GE-Proton; in Steam pick GE-Proton per-game under
   *Properties → Compatibility*.
3. **Docker + SELinux:** add `:z` to bind mounts (`-v ./data:/data:z`) to avoid
   permission denials.

## Differences vs the NixOS setup

- **Discord PTB** → stable Discord (PTB isn't on Flathub).
- **Steam / VLC / codecs / mangohud** come from RPM Fusion; proprietary apps from Flathub.
- **GNOME extensions** install from extensions.gnome.org via `gnome-extensions-cli`; if
  one isn't yet compatible with Fedora's GNOME version it's skipped with a warning.
- No `uwsm` session (plain GNOME/Wayland).
