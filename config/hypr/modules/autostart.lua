------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:
--
local dotfiles = os.getenv("HOME") .. "/ledot"
local config   = os.getenv("HOME") .. "/.config"

hl.on("hyprland.start", function ()
    hl.exec_cmd(config .. "/waybar/scripts/launch.sh")
    -- Night light schedule: hypr/hyprsunset.conf
    hl.exec_cmd("hyprsunset")
    -- Let root GUI apps (sudo gparted, etc.) open on Xwayland; local root user only
    hl.exec_cmd("xhost +si:localuser:root")
    -- hl.exec_cmd("quickshell")
    -- Bluetooth tray applet only on machines with an adapter
    hl.exec_cmd(dotfiles .. "/bin/get_bluetooth.sh && blueman-applet")
    -- Proton VPN tray icon (flatpak), no window at login
    -- hl.exec_cmd("flatpak run com.protonvpn.www --start-minimized")
    hl.exec_cmd('[ "$(hostname)" != lgcm ] && flatpak run com.protonvpn.www --start-minimized')
    -- h1.exec_cmd("swaync")
--     hl.exec_cmd(terminal)
--     hl.exec_cmd("nm-applet")
--     hl.exec_cmd("waybar & hyprpaper & firefox")
end)
