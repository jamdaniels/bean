<p align="center">
  <img src="assets/icon.png" width="128" alt="Bean app icon">
</p>

<h1 align="center">Bean</h1>

<p align="center">A tiny menu bar app that keeps your Mac awake.</p>

## Usage

- **Click** the bean to keep your Mac awake. Click again to stop.
- **Right-click** for more: Keep Display Awake, Launch at Login and Quit.

## Install

Requires macOS 13 or later.

1. Download [Bean.dmg](https://github.com/jamdaniels/bean/releases/latest/download/Bean.dmg).
2. Open it and drag Bean to Applications.
3. Open Bean. A coffee bean appears in the menu bar.

To update, quit Bean and install the new version the same way.

## Build from source

Requires Xcode 26 or later.

```sh
git clone https://github.com/jamdaniels/bean.git
cd bean
./build.sh
cp -R build/Bean.app /Applications/
```

## License

MIT
