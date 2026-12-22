# freeram

A small macOS command that gets idle memory back. It is one shell script and does not need sudo.

Example output (made-up numbers for a 16 GB Mac):

```
$ freeram
Before: 11.0 GB used, 5.0 GB available
Idle memory
  got back 3.0 GB
After:  8.0 GB used, 8.0 GB available
Memory freed: 3.0 GB
```

## How it works

macOS can hold on to idle memory until something asks for it. An app that only checks how much memory is available may see too little and refuse to start.

`freeram` asks for memory in 256 MB blocks, which makes macOS compress or drop idle memory, and then gives it all back. It stops at the first of these:

- macOS reports memory pressure
- available memory falls to 1/8 of your RAM (at least 1.5 GB)
- 300 MB of new swap has been written
- it has asked for 58% of your RAM, or 20 seconds have passed

It needs `python3`. If you don't have it, run `xcode-select --install`.

## Install

```bash
git clone https://github.com/danielproxd2/freeram.git
```

```bash
mkdir -p ~/.local/bin && cp freeram/freeram ~/.local/bin/
```

Make sure `~/.local/bin` is in your `PATH`. To uninstall, delete that file.

## Options

| Command | What it does |
|---|---|
| `freeram` | Reclaims idle memory. Closes and deletes nothing. |
| `freeram --apps` | Also lists your open apps by memory use and asks about each one before quitting it |
| `freeram --helpers` | Also force quits Apple background helpers such as widgets, Siri and photo scanning |
| `freeram --caches` | Also **permanently deletes** a fixed list of caches that apps can rebuild |
| `freeram --all` | All of the above |
| `freeram --dry-run` | Shows what would happen and changes nothing. Works with any option. |

Try `--dry-run` first. Apps are asked to quit normally and are never forced. Only the background helpers are force quit.

### Choosing what to quit

`--apps` works with whatever you have open. There is no built-in list of apps:

```
$ freeram --apps
Open apps
  Quit Web Browser? It uses about 2.1 GB. [y/N, q to stop asking] n
  Quit Photo Editor? It uses about 1.4 GB. [y/N, q to stop asking] y
  quit Photo Editor
```

- It asks about apps using 100 MB or more, including menu bar apps. Pressing Return keeps an app open.
- It leaves out Finder and the app you run it from, such as your terminal.
- Apps that run virtual machines can use more memory than shown.

## What to expect

- How much you get back depends on how much idle memory macOS is holding. Running it again soon after frees much less.
- `--helpers` frees little, and macOS restarts the helpers it needs.
- `--caches` frees disk space, not memory.
- The gain does not last. Memory fills up again as you use your Mac.
- Your Mac may feel slower for a moment afterwards, because compressed memory and cached files have to be brought back.
- The numbers can differ a little from Activity Monitor.
- Tested on Apple silicon with macOS 27. Results on other Macs will vary.
- Don't run it in the middle of heavy work such as a video export, because it can slow that down for a moment.

## Tests

```bash
tests/test.sh
```

The tests use a temporary home folder and fake tools, so they don't touch your files or apps.

## License

MIT. Built with [Claude Code](https://claude.com/claude-code).
