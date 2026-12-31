# Launcher

Engehost Games is one Windows program. It lists the games, installs them, starts them, and keeps them and itself up to date from the GitHub releases of this repository. It lives in `launcher/`.

## What the player sees

1. They download `EngehostGames.exe` from the latest release and run it. There is no installer and no admin prompt.
2. The window shows Oil and Iron with its picture, its version, the release notes, and one button: Install, Update or Play.
3. It checks for releases when it opens and every 30 minutes after that. An installed game updates by itself unless it is running. Both players of a match need the same version, so Play waits for an update that is under way.
4. Without a connection, an installed game still starts.
5. A new launcher downloads in the background and takes over at the next start, or at once from a Restart button.

## Who can read the releases

The repository is public, so that everybody can read its releases. A launcher cannot carry a token for a private one, because anyone could take it out. `License.md` allows playing the releases and nothing else.

## Releases

One repository holds both programs, told apart by tag.

| | Game | Launcher |
| --- | --- | --- |
| Tag | `v0.2.0`, as now | `launcher-v1.0.0` |
| File | `OilAndIron-windows-x64-v0.2.0.zip`, as now | `EngehostGames.exe` |
| Marked "latest" | No | Yes, so `releases/latest/download/EngehostGames.exe` never changes |

- The launcher reads the list of releases, skips drafts and prereleases, and takes the highest version for each tag prefix.
- GitHub gives a SHA-256 with every file. The launcher checks it before it unpacks or runs anything.
- A pushed tag is all it takes: CI builds, checks and publishes. The message of the tag is what the launcher shows as news, so write one: `git tag -a v0.2.0 -m "What is new"`.

## How it is built

- A second small Godot project in `launcher/`. The game does not import it, because Godot skips folders that hold a project of their own. It uses the same editor, export templates and CI steps as the game. No networking plugin.
- The list of games is an array in the code: name, tag prefix, file name, program, picture. A second game is one more entry and a launcher release. No registry server.
- Built-in parts are enough: `HTTPRequest`, `FileAccess.get_sha256`, `ZIPReader`, `OS.create_process`.
- The export embeds its data, so it is one file of about 105 MB.
- `engehost-launcher` from 2024, written in Go, is not reused. It installs into Program Files as admin, stops with an error when offline, and needs a registry server that is down now.

## Files on the player's machine

```
%LOCALAPPDATA%\Engehost Games\
  EngehostGames.exe
  oil-and-iron\
    v0.2.0\OilAndIron.exe …
    installed.json
```

- First run copies the launcher there and makes a Start menu shortcut.
- A game unpacks into a new version folder. `installed.json` changes only after the check and the unpacking are done, so a broken download never harms the working version. The previous version is removed after that.
- Windows lets a running program be renamed. The launcher renames itself to `.old`, puts the new file in place, and starts it. If the new file cannot be put in place, it renames the old one back. The next start deletes `.old`.

## Checks

- `launcher/test.sh` runs finding, downloading, checking, unpacking and swapping against made-up releases, with damaged, missing and hostile files. CI runs it with the tests of the game.
- `launcher/test_update.py` starts a real old build from a downloads folder. It has to move in, update a game, and replace itself with the new build, and that one has to start. CI does this on Windows before it publishes.

## Known limits

- The program is not signed, so Windows SmartScreen warns on first download. A certificate costs money every year. Decide before giving it to strangers.
- GitHub allows 60 requests an hour for each address without sign-in. The launcher needs one per check.
- Windows only, as the game. Linux and macOS need a game export first.
- Updates download the whole zip, 44 MB now. Smaller patches are not worth it yet.
