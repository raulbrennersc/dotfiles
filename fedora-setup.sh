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
  gnome-tweaks dconf-editor qt6ct qt6-qtdeclarative \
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
info "Removing GNOME apps I don't use"
# -----------------------------------------------------------------------------
sudo dnf remove -y --no-autoremove \
  gnome-tour gnome-music gnome-terminal epiphany geary evince papers \
  gnome-characters totem tali iagno hitori atomix 2>/dev/null || true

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
export QT_QPA_PLATFORMTHEME=qt6ct
export QS_ICON_THEME=Papirus-Dark
command -v oh-my-posh >/dev/null && eval "\$(oh-my-posh init bash --config '$CONFIGS/oh-my-posh/custom.omp.toml')"
# <<< dotfiles setup <<<
EOF

# Session-wide env (graphical apps), incl. MangoHud overlay everywhere.
mkdir -p "$HOME/.config/environment.d"
cat > "$HOME/.config/environment.d/10-dotfiles.conf" <<'EOF'
EDITOR=nvim
QT_QPA_PLATFORMTHEME=qt6ct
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
info "GNOME extensions + dconf settings"
# -----------------------------------------------------------------------------
pipx install gnome-extensions-cli 2>/dev/null || pipx upgrade gnome-extensions-cli 2>/dev/null || true
GEXT="$HOME/.local/bin/gext"
EXT_UUIDS=(
  display-brightness-ddcutil@themightydeity.github.com
  dash-to-dock@micxgx.gmail.com
  color-picker@tuberry
  appindicatorsupport@rgcjonas.gmail.com
  Vitals@CoreCoding.com
  clipboard-indicator@tudmotu.com
)
if [[ -x "$GEXT" ]]; then
  for uuid in "${EXT_UUIDS[@]}"; do
    "$GEXT" install "$uuid" 2>/dev/null || warn "extension $uuid unavailable for this GNOME version (install later)."
  done
else
  warn "gnome-extensions-cli not available; install extensions manually from extensions.gnome.org."
fi

# Load all GNOME preferences (keybindings, theme, workspaces, extension settings).
dconf load / <<'EOF'
[org/gnome/mutter]
dynamic-workspaces=false

[org/gnome/shell]
disable-user-extensions=false
enabled-extensions=['display-brightness-ddcutil@themightydeity.github.com', 'dash-to-dock@micxgx.gmail.com', 'color-picker@tuberry', 'appindicatorsupport@rgcjonas.gmail.com', 'Vitals@CoreCoding.com', 'clipboard-indicator@tudmotu.com']

[org/gnome/shell/keybindings]
screen-brightness-down=@as []
screen-brightness-up=@as []
screen-brightness-down-monitor=@as []
screen-brightness-up-monitor=@as []
focus-active-notification=@as []
switch-to-application-1=@as []
switch-to-application-2=@as []
switch-to-application-3=@as []
switch-to-application-4=@as []
toggle-message-tray=@as []
show-screenshot-ui=['<Shift><Super>s']

[org/gnome/desktop/wm/preferences]
button-layout='close:appmenu'
num-workspaces=2

[org/gnome/desktop/wm/keybindings]
activate-window-menu=@as []
close=['<Super>q']
maximize=['<Super>m']
move-to-workspace-1=['<Shift><Super>1']
move-to-workspace-2=['<Shift><Super>2']
move-to-workspace-3=['<Shift><Super>3']
move-to-workspace-4=['<Shift><Super>4']
show-desktop=['<Super>d']
switch-applications=@as []
switch-applications-backward=@as []
switch-input-source=@as []
switch-input-source-backward=@as []
switch-to-workspace-1=['<Super>1']
switch-to-workspace-2=['<Super>2']
switch-to-workspace-3=['<Super>3']
switch-to-workspace-4=['<Super>4']
switch-to-workspace-left=['<Super>j']
switch-to-workspace-right=['<Super>k']
switch-windows=['<Alt>Tab']
switch-windows-backward=['<Shift><Alt>Tab']
unmaximize=['<Super>Down', '<Alt>F5']

[org/gnome/desktop/peripherals/mouse]
accel-profile='flat'

[org/gnome/desktop/input-sources]
xkb-options=['terminate:ctrl_alt_bksp', 'lv3:menu_switch', 'caps:escape']
sources=[('xkb', 'br')]

[org/gnome/desktop/interface]
show-battery-percentage=true
clock-format='24h'
clock-show-seconds=true
color-scheme='prefer-dark'
accent-color='blue'
enable-hot-corners=false
icon-theme='Papirus-Dark'
gtk-theme='adw-gtk3-dark'
clock-show-weekday=true
cursor-theme='Adwaita'
cursor-size=24

[org/gnome/desktop/file-chooser]
clock-format='24h'

[org/gnome/desktop/search-providers]
disabled=['org.gnome.Calculator.desktop', 'org.gnome.Calendar.desktop', 'org.gnome.clocks.desktop', 'org.gnome.Contacts.desktop', 'org.gnome.Characters.desktop', 'org.gnome.Epiphany.desktop']
sort-order=['org.gnome.Settings.desktop', 'org.gnome.Nautilus.desktop', 'org.gnome.Contacts.desktop', 'org.gnome.Software.desktop', 'org.gnome.Epiphany.desktop', 'org.gnome.Characters.desktop', 'org.gnome.Calculator.desktop', 'org.gnome.Calendar.desktop', 'org.gnome.clocks.desktop', 'org.gnome.Weather.desktop']

[org/gnome/system/location]
enabled=false

[org/gnome/settings-daemon/plugins/media-keys]
home=['<Super>e']
custom-keybindings=['/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0/']
screen-brightness-up=@as []
screen-brightness-down=@as []

[org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/custom0]
binding='<Super>t'
command='wezterm'
name='wezterm'

[org/gnome/settings-daemon/plugins/power]
sleep-inactive-battery-type='nothing'
sleep-inactive-ac-type='nothing'
power-button-action='nothing'

[org/gnome/desktop/session]
idle-delay=uint32 0

[org/gnome/shell/extensions/clipboard-indicator]
toggle-menu=['<Super>v']
open-at-cursor=true
history-size=100
cache-size=100
display-mode=3

[org/gnome/shell/extensions/display-brightness-ddcutil]
button-location=1
ddcutil-binary-path='/usr/bin/ddcutil'
ddcutil-queue-ms=130.0
ddcutil-sleep-multiplier=40.0
decrease-brightness-shortcut=['XF86MonBrightnessDown']
hide-system-indicator=true
increase-brightness-shortcut=['XF86MonBrightnessUp']
position-system-menu=3.0
show-osd=true
step-change-keyboard=5.0

[org/gnome/shell/extensions/dash-to-dock]
disable-overview-on-startup=true
always-center-icons=false
apply-custom-theme=false
background-color='rgb(48,48,48)'
background-opacity=1.0
click-action='focus-minimize-or-previews'
custom-background-color=true
custom-theme-customize-running-dots=true
custom-theme-running-dots-color='rgb(120,160,255)'
custom-theme-shrink=true
dash-max-icon-size=48
dock-fixed=false
dock-position='BOTTOM'
extend-height=false
height-fraction=0.9
hot-keys=false
intellihide-mode='FOCUS_APPLICATION_WINDOWS'
isolate-workspaces=false
running-indicator-dominant-color=false
running-indicator-style='DASHES'
show-mounts=false
show-show-apps-button=true
show-trash=false
transparency-mode='FIXED'

[org/gnome/shell/extensions/color-picker]
enable-shortcut=true
color-picker-shortcut=['<Super>b']
enable-systray=false

[org/gnome/shell/extensions/vitals]
menu-centered=true
hot-sensors=['_memory_usage_', '_processor_usage_', '__temperature_avg__']
EOF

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
