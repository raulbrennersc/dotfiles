#!/usr/bin/env bash
# GNOME-specific setup, split out of fedora-setup.sh.
#
# Removes unused GNOME apps, installs gnome-tweaks + dconf-editor + my shell
# extensions, and loads all my GNOME dconf settings (keybindings, theme,
# workspaces, extension configs).
#
# fedora-setup.sh sources this file. On Fedora KDE, comment out the `source`
# line in fedora-setup.sh to skip everything here.
# It can also be run on its own:  ./fedora-gnome.sh

# Fallbacks so this works whether sourced by fedora-setup.sh or run standalone.
type info >/dev/null 2>&1 || info() { printf '\n\033[1;34m==>\033[0m \033[1m%s\033[0m\n' "$*"; }
type warn >/dev/null 2>&1 || warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*"; }

# -----------------------------------------------------------------------------
info "GNOME: tools (gnome-tweaks, dconf-editor)"
# -----------------------------------------------------------------------------
sudo dnf install -y --skip-unavailable gnome-tweaks dconf-editor

# -----------------------------------------------------------------------------
info "GNOME: removing apps I don't use"
# -----------------------------------------------------------------------------
sudo dnf remove -y --no-autoremove \
  gnome-tour gnome-music gnome-terminal epiphany geary evince papers \
  gnome-characters totem tali iagno hitori atomix 2>/dev/null || true

# -----------------------------------------------------------------------------
info "GNOME: extensions + dconf settings"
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
