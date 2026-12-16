# Remote Play Mode

A tiny macOS menu bar app that removes Wi-Fi stutter during PS Remote Play.

macOS periodically hops the Wi-Fi radio onto AirDrop's peer-to-peer link (`awdl0`), which shows up as lag spikes in a stream. While **Streaming Mode** is on, the app keeps `awdl0` down and holds the Mac awake (`caffeinate -dis`). Turn it off and everything goes back to normal.

- **Automatic:** turns on when PS Remote Play launches and off when it quits (toggle in the menu).
- **Manual:** left-click the menu bar icon to flip it; right-click for the menu.
- **One password, once:** the first time, it installs a narrow sudoers rule that allows only `ifconfig awdl0 up` and `ifconfig awdl0 down`. No daemon, nothing else runs as root.
- **While it's on:** AirDrop, Sidecar and Universal Control are unavailable.

## Build

Requires macOS 14+ and Swift 6.

```sh
./build.sh      # builds, signs ad hoc, installs to /Applications
swift test      # state machine + icon geometry tests
```

The app icon is generated from `Resources/AppIcon-1024.png` at build time.

## Uninstall

Use **Uninstall…** in the right-click menu, or run `./uninstall.sh`. Either one restores `awdl0`, removes the sudoers rule, the app and its settings.
