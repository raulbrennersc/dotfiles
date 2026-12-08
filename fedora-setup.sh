#!/usr/bin/env bash
#
# fedora-setup.sh — reproduce my desktop setup on a bare Fedora Workstation install.
#
# Run as your normal user (NOT root) from inside this repo:
#     ./fedora-setup.sh
#
# It is safe to re-run: every step is idempotent. See README-FEDORA.md for the
# handful of manual steps (Secure Boot for EAC, re-login for GNOME extensions).

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIGS="$SCRIPT_DIR/configs"
FEDORA_VER="$(rpm -E %fedora)"

info() { printf '\n\033[1;34m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m[err]\033[0m %s\n' "$*" >&2; exit 1; }

[[ $EUID -ne 0 ]] || die "Run as your normal user, not root (the script uses sudo where needed)."
command -v dnf >/dev/null || die "This script is for Fedora (dnf not found)."
sudo -v || die "sudo is required."

# -----------------------------------------------------------------------------
info "Enabling repositories (RPM Fusion, Flathub, Docker CE)"
# -----------------------------------------------------------------------------
sudo dnf install -y \
  "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${FEDORA_VER}.noarch.rpm" \
  "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${FEDORA_VER}.noarch.rpm" || warn "RPM Fusion already present or failed."

sudo dnf install -y dnf-plugins-core

# Full (unfiltered) Flathub at the user level, so proprietary apps resolve.
flatpak remote-add --if-not-exists --user flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak remote-modify --user --enable flathub 2>/dev/null || true

# Docker CE repo (dnf5 syntax, fall back to dnf4).
sudo dnf config-manager addrepo --overwrite --from-repofile=https://download.docker.com/linux/fedora/docker-ce.repo 2>/dev/null \
  || sudo dnf config-manager --add-repo https://download.docker.com/linux/fedora/docker-ce.repo 2>/dev/null \
  || warn "Could not add the Docker repo."

# COPR for wezterm (not in Fedora proper).
sudo dnf -y copr enable wezfurlong/wezterm-nightly 2>/dev/null || warn "wezterm COPR not enabled."

# -----------------------------------------------------------------------------
info "Installing packages from the repos"
# -----------------------------------------------------------------------------
# --skip-unavailable keeps the run going if a single name is missing on your
# Fedora version instead of aborting the whole script.
sudo dnf install -y --skip-unavailable \
  git curl vim-enhanced neovim tmux sqlite unzip less wl-clipboard \
  fzf ripgrep fd-find newt cmatrix fastfetch cava jq \
  ddcutil solaar playerctl \
  firefox chromium qbittorrent vlc libreoffice \
  qt6ct qt6-qtdeclarative \
  papirus-icon-theme adwaita-icon-theme adw-gtk3-theme \
  jetbrains-mono-fonts-all google-noto-sans-cjk-fonts google-noto-color-emoji-fonts \
  cargo rust \
  fuse fuse-libs xhost \
  pipx python3-pip \
  wezterm \
  mesa-vulkan-drivers mesa-vulkan-drivers.i686 \
  mangohud mangohud.i686 \
  steam steam-devices gamemode \
  docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin \
  openssh-server

# ffmpeg: swap the stripped-down fedora build for the full RPM Fusion one.
sudo dnf swap -y --allowerasing ffmpeg-free ffmpeg 2>/dev/null \
  || sudo dnf install -y --skip-unavailable ffmpeg || warn "ffmpeg (full) not installed."

# ghostty: try Fedora proper, then a COPR.
sudo dnf install -y ghostty 2>/dev/null \
  || { sudo dnf -y copr enable scottames/ghostty 2>/dev/null && sudo dnf install -y ghostty; } \
  || warn "ghostty not installed."

# -----------------------------------------------------------------------------
info "Installing Flatpak apps"
# -----------------------------------------------------------------------------
# Discord PTB isn't on Flathub; using stable Discord. Fortnite/Epic runs through Heroic.
FLATPAKS=(
  com.spotify.Client
  com.discordapp.Discord
  io.dbeaver.DBeaverCommunity
  com.usebruno.Bruno
  io.github.alainm23.planify
  com.dec05eba.gpu_screen_recorder
  net.davidotek.pupgui2
  com.heroicgameslauncher.hgl
)
for app in "${FLATPAKS[@]}"; do
  flatpak install -y --user flathub "$app" || warn "Flatpak $app failed."
done

# -----------------------------------------------------------------------------
info "Installing tools not in any repo (Claude Code, oh-my-posh, stylua, Nerd Font)"
# -----------------------------------------------------------------------------
mkdir -p "$HOME/.local/bin"

# Claude Code (official native installer -> ~/.local/bin/claude).
curl -fsSL https://claude.ai/install.sh | bash || warn "Claude Code install failed."

# oh-my-posh prompt.
curl -s https://ohmyposh.dev/install.sh | bash -s -- -d "$HOME/.local/bin" || warn "oh-my-posh install failed."

# stylua (Lua formatter) via cargo.
"$HOME/.cargo/bin/cargo" install stylua 2>/dev/null || cargo install stylua || warn "stylua install failed."

# lua-language-server (not packaged for Fedora; upstream prebuilt binary).
LLS_URL="$(curl -fsSL https://api.github.com/repos/LuaLS/lua-language-server/releases/latest \
  | jq -r '.assets[] | select(.name|endswith("linux-x64.tar.gz")) | .browser_download_url')"
if [[ -n "${LLS_URL:-}" ]]; then
  tmp="$(mktemp -d)"
  if curl -fsSL -o "$tmp/lls.tar.gz" "$LLS_URL"; then
    rm -rf "$HOME/.local/share/lua-language-server"
    mkdir -p "$HOME/.local/share/lua-language-server"
    tar -xzf "$tmp/lls.tar.gz" -C "$HOME/.local/share/lua-language-server"
    ln -sfn "$HOME/.local/share/lua-language-server/bin/lua-language-server" \
      "$HOME/.local/bin/lua-language-server"
  else
    warn "lua-language-server download failed."
  fi
  rm -rf "$tmp"
else
  warn "lua-language-server release lookup failed."
fi

# JetBrains Mono Nerd Font.
if ! fc-list | grep -qi "JetBrainsMono Nerd"; then
  tmp="$(mktemp -d)"
  if curl -fsSL -o "$tmp/JetBrainsMono.zip" \
      https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip; then
    mkdir -p "$HOME/.local/share/fonts/JetBrainsMonoNerd"
    unzip -oq "$tmp/JetBrainsMono.zip" -d "$HOME/.local/share/fonts/JetBrainsMonoNerd"
    fc-cache -f "$HOME/.local/share/fonts" >/dev/null
  else
    warn "Nerd Font download failed."
  fi
  rm -rf "$tmp"
fi

# -----------------------------------------------------------------------------
info "Installing the latest GE-Proton for Steam"
# -----------------------------------------------------------------------------
GE_DIR="$HOME/.local/share/Steam/compatibilitytools.d"
mkdir -p "$GE_DIR"
GE_URL="$(curl -fsSL https://api.github.com/repos/GloriousEggroll/proton-ge-custom/releases/latest \
  | jq -r '.assets[] | select(.name|endswith(".tar.gz")) | .browser_download_url')"
GE_NAME="$(basename "${GE_URL:-}" .tar.gz)"
if [[ -n "$GE_NAME" && ! -d "$GE_DIR/$GE_NAME" ]]; then
  tmp="$(mktemp -d)"
  curl -fsSL -o "$tmp/ge.tar.gz" "$GE_URL" && tar -xzf "$tmp/ge.tar.gz" -C "$GE_DIR" \
    && info "Installed $GE_NAME (select it per-game in Steam > Compatibility)."
  rm -rf "$tmp"
else
  warn "GE-Proton already present or lookup failed."
fi

# -----------------------------------------------------------------------------
info "Groups, kernel modules and udev rules (i2c/ddcutil, uinput/Solaar, VIA/Vial)"
# -----------------------------------------------------------------------------
getent group i2c >/dev/null || sudo groupadd i2c
sudo usermod -aG wheel,docker,i2c,input,dialout "$USER"

sudo tee /etc/modules-load.d/dotfiles.conf >/dev/null <<'EOF'
i2c-dev
uinput
EOF

sudo tee /etc/udev/rules.d/99-dotfiles.rules >/dev/null <<'EOF'
# Solaar on Wayland needs uinput access for the 'input' group
KERNEL=="uinput", GROUP="input", MODE="0660", OPTIONS+="static_node=uinput"
# ddcutil monitor control via i2c
KERNEL=="i2c-[0-9]*", GROUP="i2c", MODE="0660"
EOF

sudo tee /etc/udev/rules.d/92-vial.rules >/dev/null <<'EOF'
# VIA / Vial keyboard configuration access
KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{serial}=="*vial:f64c2b3c*", MODE="0660", GROUP="users", TAG+="uaccess", TAG+="udev-acl"
EOF
sudo udevadm control --reload && sudo udevadm trigger || true

# -----------------------------------------------------------------------------
info "System services (Docker, SSH, systemd-resolved DoT/DNSSEC, timezone)"
# -----------------------------------------------------------------------------
sudo systemctl enable --now docker.socket 2>/dev/null || warn "docker not enabled."
sudo systemctl enable --now sshd 2>/dev/null || warn "sshd not enabled."
sudo timedatectl set-timezone America/Sao_Paulo || true

sudo mkdir -p /etc/systemd/resolved.conf.d
sudo tee /etc/systemd/resolved.conf.d/dotfiles.conf >/dev/null <<'EOF'
[Resolve]
DNS=1.1.1.1#one.one.one.one 1.0.0.1#one.one.one.one 2606:4700:4700::1111#one.one.one.one 2606:4700:4700::1001#one.one.one.one
FallbackDNS=1.1.1.1#one.one.one.one 1.0.0.1#one.one.one.one 2606:4700:4700::1111#one.one.one.one 2606:4700:4700::1001#one.one.one.one
DNSOverTLS=yes
DNSSEC=yes
Domains=~.
EOF
sudo systemctl restart systemd-resolved || true

# -----------------------------------------------------------------------------
info "Symlinking config directories from the repo"
# -----------------------------------------------------------------------------
link() {  # link <target> <source-inside-configs>
  local target="$1" src="$CONFIGS/$2"
  [[ -e "$src" ]] || { warn "missing $src"; return; }
  rm -rf "$target"
  mkdir -p "$(dirname "$target")"
  ln -sfn "$src" "$target"
}
link "$HOME/.docker"              .docker
link "$HOME/.local/bin/scripts"   scripts
link "$HOME/.config/nvim"         nvim
link "$HOME/.config/tmux"         tmux
link "$HOME/.config/wezterm"      wezterm
link "$HOME/.config/ghostty"      ghostty
link "$HOME/.config/fastfetch"    fastfetch
link "$HOME/.config/cava"         cava
link "$HOME/.config/solaar"       solaar
link "$HOME/.config/autostart"    autostart

# -----------------------------------------------------------------------------
info "Shell: bashrc, PATH, env vars, oh-my-posh"
# -----------------------------------------------------------------------------
touch "$HOME/.bashrc"
sed -i '/# >>> dotfiles setup >>>/,/# <<< dotfiles setup <<</d' "$HOME/.bashrc"
cat >> "$HOME/.bashrc" <<EOF
# >>> dotfiles setup >>>
source "$CONFIGS/bashrc"
export PATH="\$HOME/.local/bin:\$HOME/.local/bin/scripts:\$HOME/.cargo/bin:\$PATH"
export EDITOR=nvim
# Uncomment to force qt6ct theming for Qt apps (leave off on KDE Plasma).
#export QT_QPA_PLATFORMTHEME=qt6ct
export QS_ICON_THEME=Papirus-Dark
command -v oh-my-posh >/dev/null && eval "\$(oh-my-posh init bash --config '$CONFIGS/oh-my-posh/custom.omp.toml')"
# <<< dotfiles setup <<<
EOF

# Session-wide env (graphical apps), incl. MangoHud overlay everywhere.
mkdir -p "$HOME/.config/environment.d"
cat > "$HOME/.config/environment.d/10-dotfiles.conf" <<'EOF'
EDITOR=nvim
# Uncomment to force qt6ct theming for Qt apps (leave off on KDE Plasma).
#QT_QPA_PLATFORMTHEME=qt6ct
QS_ICON_THEME=Papirus-Dark
MANGOHUD=1
EOF

# -----------------------------------------------------------------------------
info "Git and SSH config"
# -----------------------------------------------------------------------------
git config --global user.name "Raul Costa"
git config --global user.email "raulbrennersc@gmail.com"
git config --global core.editor vim
git config --global init.defaultBranch main
git config --global push.autoSetupRemote true
git config --global url."git@github.com:raulbrennersc/".insteadOf "me:"
git config --global url."git@github.com:".insteadOf "gh:"
git config --global url."git@gitlab.com:".insteadOf "gl:"
git config --global url."https://github.com/".insteadOf "ghs:"
git config --global url."https://gitlab.com/".insteadOf "gls:"

mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
touch "$HOME/.ssh/config"
sed -i '/# >>> dotfiles setup >>>/,/# <<< dotfiles setup <<</d' "$HOME/.ssh/config"
cat >> "$HOME/.ssh/config" <<'EOF'
# >>> dotfiles setup >>>
Host *.devcontainer
    HostName localhost
    User dev
    ForwardAgent yes
    ForwardX11 yes
    ForwardX11Trusted yes
# <<< dotfiles setup <<<
EOF
chmod 600 "$HOME/.ssh/config"

# -----------------------------------------------------------------------------
info "MangoHud config"
# -----------------------------------------------------------------------------
mkdir -p "$HOME/.config/MangoHud"
cat > "$HOME/.config/MangoHud/MangoHud.conf" <<'EOF'
no_display
gpu_stats
gpu_temp
gpu_core_clock
cpu_stats
cpu_temp
vram
fps
frametime
vulkan_driver
wine
vsync=0
fps_limit=60,144
toggle_hud=Shift_L+F12
toggle_fps_limit=Shift_L+F1
EOF

# -----------------------------------------------------------------------------
info "xhost-local user service (X access for devcontainers)"
# -----------------------------------------------------------------------------
mkdir -p "$HOME/.config/systemd/user"
cat > "$HOME/.config/systemd/user/xhost-local.service" <<'EOF'
[Unit]
Description=Allow local users to connect to X server
After=graphical-session.target
PartOf=graphical-session.target

[Service]
Type=oneshot
ExecStart=/usr/bin/xhost +local:
RemainAfterExit=yes

[Install]
WantedBy=graphical-session.target
EOF
systemctl --user daemon-reload || true
systemctl --user enable xhost-local.service 2>/dev/null || true

# -----------------------------------------------------------------------------
# Desktop-environment-specific setup. The GNOME bits live in fedora-gnome.sh.
# On Fedora KDE (or any non-GNOME spin), comment out the next line.
source "$SCRIPT_DIR/fedora-gnome.sh"

# -----------------------------------------------------------------------------
info "Optional: /mnt/media mount (only if a disk labelled 'media' exists)"
# -----------------------------------------------------------------------------
if sudo blkid -L media >/dev/null 2>&1; then
  sudo mkdir -p /mnt/media
  if ! grep -q 'LABEL=media' /etc/fstab; then
    echo 'LABEL=media  /mnt/media  ext4  nofail,defaults  0  2' | sudo tee -a /etc/fstab >/dev/null
  fi
  sudo systemctl daemon-reload && sudo mount -a || true
else
  warn "No disk labelled 'media' found — skipped /mnt/media."
fi

# -----------------------------------------------------------------------------
info "Done."
# -----------------------------------------------------------------------------
cat <<'EOF'

Next / manual steps:
  1. Log out and back in (or reboot). Needed for: group membership
     (docker/i2c/input), GNOME extensions, environment.d variables.
  2. GNOME extensions: if any reported "unavailable for this GNOME version",
     re-run after they're updated, or install from extensions.gnome.org.
  3. Fortnite / EAC v2:
       - Enable Secure Boot in your UEFI firmware (EAC v2 REQUIRES it;
         Fedora's kernel is already signed, so it just works once enabled).
       - Verify afterwards:  bootctl status   # 'Secure Boot: enabled'
       - Launch Fortnite via Heroic Games Launcher (installed) with a recent
         GE-Proton selected. In Steam, pick GE-Proton per-game under
         Properties > Compatibility.
  4. Docker + SELinux: add ':z' to bind mounts (e.g. -v ./data:/data:z) or
     your devcontainer flow will hit permission denials.

EOF
