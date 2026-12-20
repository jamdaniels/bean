<p align="center">
  <img src="assets/icon.png" width="128" alt="Bean app icon">
</p>

<h1 align="center">Bean</h1>

<p align="center">A tiny menu bar app that keeps your Mac awake.</p>

<p align="center">
  <img src="assets/screenshot.jpg" width="640" alt="Bean in the menu bar with its right-click menu open">
</p>

## Usage

- **Click** the bean to keep your Mac awake. Click again to stop.
- **Right-click** for more: Keep Display Awake, Launch at Login and Quit.

## Good to know

- Bean prevents idle sleep. Closing the lid or choosing Sleep still puts your Mac to sleep.
- The display can still turn off unless **Keep Display Awake** is on.
- Bean always starts switched off, also with Launch at Login.
- No network access, no tracking. Releases are signed and notarized by Apple.

## Install

Requires macOS 13 or later.

1. Download [Bean.dmg](https://github.com/jamdaniels/bean/releases/latest/download/Bean.dmg).
2. Open it and drag Bean to Applications.
3. Open Bean. A coffee bean appears in the menu bar.

To update, quit Bean and install the new version the same way.

## Build from source

Requires the full Xcode 26 or later, not just the Command Line Tools.

```sh
git clone https://github.com/jamdaniels/bean.git
cd bean
./build.sh
cp -R build/Bean.app /Applications/
```

## Contributing

Bug reports are welcome. Bean stays small on purpose, so please open an issue before a pull request.

## License

[MIT](LICENSE)
