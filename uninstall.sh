#!/bin/zsh
# Removes Remote Play Mode completely and turns AirDrop's link back on.
osascript -e 'quit app id "local.remoteplaymode"' 2>/dev/null
sudo /sbin/ifconfig awdl0 up
sudo rm -f /etc/sudoers.d/remote-play-mode
rm -rf "/Applications/Remote Play Mode.app"
defaults delete local.remoteplaymode 2>/dev/null
echo "Removed. awdl0: $(ifconfig awdl0 | head -1)"
