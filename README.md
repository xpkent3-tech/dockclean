# DockClean

A small macOS menu bar app that quits your open apps with one shortcut, so the Dock is tidy again.

## Use

1. Press **⌃⌥⌘K**.
2. Untick the apps you want to keep open. Your choice is remembered.
3. Press **Return** to quit the rest, or **Esc** to cancel.

The menu bar icon lets you change the shortcut and turn on **Open at Login**.

It sends a normal Quit, never a force quit, so apps with unsaved work can still ask you first.
Finder is never listed. Icons pinned to the Dock stay where they are.

## Build from source

Needs macOS 13 or later and Xcode or its command line tools.

```bash
./build.sh install
```

This builds a universal app (Apple silicon and Intel), copies it to `/Applications` and opens it.

## Release

`./release.sh` makes a disk image. With a Developer ID certificate and a saved `notarytool`
login it also signs and notarizes it; without them the image is for local testing only.
Forks should set `TEAM_ID` to their own team.

DockClean is not on the Mac App Store: sandboxed apps cannot quit other apps.

## License

[MIT](LICENSE)
