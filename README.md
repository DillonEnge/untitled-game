# Oil and Iron

Temporary title for this tabletop war game.

Play the current web build at [https://oil.engehost.net/](https://oil.engehost.net/).

Design docs: [https://oil.engehost.net/docs/](https://oil.engehost.net/docs/)

Technical docs: [https://oil.engehost.net/docs/technical/](https://oil.engehost.net/docs/technical/)

On Windows, get the launcher: [EngehostGames.exe](https://github.com/DillonEnge/untitled-game/releases/latest/download/EngehostGames.exe). It installs the game, starts it, and keeps the game and itself up to date. Its source is in [launcher/](launcher), and [LAUNCHER_PLAN.md](LAUNCHER_PLAN.md) says how it works.

Without the launcher, take a zip from the [releases page](https://github.com/DillonEnge/untitled-game/releases). Extract the zip and run `OilAndIron.exe`. The licenses of the works of others in it are in its `licenses` folder. Keep `OilAndIron.pck`, `purr_godot.windows.x86_64.dll`, and the `purr` folder beside the executable.

The code is public to read, not to use. See [License.md](License.md): play the releases, and nothing else. No copying, no derivatives, no scraping, no AI training.

Auth is off by default. Start the game with `--auth` to require auth-me login before Host or Join. Use `--auth` only among people you trust: every player needs `AUTH_API_KEY`, and the host receives the guest's login token.
