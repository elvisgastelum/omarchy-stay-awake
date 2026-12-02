# Stay Awake for Omarchy

A coffee mug in the [Omarchy](https://omarchy.org/) bar that keeps your system
awake, with no screensaver and no idle lock, plus a **clean mode** that turns
the keyboard off and the screen dark while you wipe the laptop down.

The icon sits left of the clock and **only shows while stay-awake or clean
mode is on**, so it costs no bar space the rest of the time. Like the
built-in reminder and recording indicators, it peeks in, dimmed, while the
pointer is on the bar, so you can click it even when everything is off.

- **Left-click:** open the panel. It has two tabs:
  - **Stay Awake:** turn it on or off, or stay awake for a preset time.
  - **Clean Mode:** pick a length (30 s to 5 min) and start it.
- **Right-click:** cycle through timed presets (30 min → 1 h → 2 h → off).
  The time left shows next to the mug, and idle lock comes back on by itself
  when it runs out.
- It's in English and Spanish and follows your Omarchy language.

## Clean mode

1. Start it from the panel or from **Omarchy menu → Trigger → Clean Mode**.
2. A 3-second countdown gives you time to lift your hands. Press Esc to
   cancel.
3. The keyboard (power key included) is turned off in Hyprland, the screen
   and keyboard backlights go to 0, and a black layer covers every monitor and
   swallows any stray input. Idle lock is held off while it runs.
4. It ends by itself when the time runs out (default 60 s, at most 10 min).
   To end it early, **press and hold the trackpad without moving for 3
   seconds**. Wiping the trackpad won't trigger this, because any movement
   restarts the hold.

Everything goes back the way it was: keyboard, brightness, keyboard backlight,
and stay-awake (if clean mode turned it on). The work happens in
`bin/clean-mode`, outside the shell. Its watchdog ends clean mode at the
deadline even if the shell reloads or crashes, so the keyboard always comes
back. From a terminal: `bin/clean-mode start [seconds] | stop | status`.

## Omarchy menu entries

Add these to `~/.config/omarchy/extensions/omarchy-menu.jsonc` to start either
feature while the icon is hidden:

```jsonc
"trigger.stay-awake": {"icon":"","label":"Stay Awake","aliases":["stay-awake","awake","caffeine"],"checked":"[[ -f ~/.local/state/omarchy/indicators/stay-awake ]]","action":"omarchy-toggle-idle"},
"trigger.clean-mode": {"icon":"󰃢","label":"Clean Mode","aliases":["clean-mode","clean"],"action":"bash ~/.config/omarchy/plugins/elvisgastelum.stay-awake/bin/clean-mode start"},
```

It uses the same state as Omarchy's built-in stay-awake indicator and
`omarchy toggle idle`, so they always agree. Turning stay-awake off from
either of them also cancels a running timer, and a running timer survives a
shell restart.

## Screenshots

| State | Bar |
|-------|-----|
| Idle allowed (dimmed) | ![Stay Awake off](screenshots/off.png) |
| Staying awake | ![Stay Awake on](screenshots/on.png) |
| Timed, with countdown | ![Stay Awake on a timer](screenshots/timed.png) |

The tooltip shows the time left and what each click does next:

![Stay Awake tooltip](screenshots/tooltip.png)

## Install

On an Omarchy system:

```bash
omarchy plugin add https://github.com/elvisgastelum/omarchy-stay-awake.git --enable
```

Or from a clone of this repo:

```bash
make install
```

The widget goes in `centerBegin`, left of the clock. To move it:

```bash
omarchy bar move elvisgastelum.stay-awake --section right
```

### Hide the built-in indicator

Omarchy's own indicators widget, left of the clock, also shows a mug while
stay-awake is on, so you'd see two. To hide only that one and keep the other
built-in indicators:

```bash
omarchy bar set omarchy.indicators items '["PasswordlessSudo","ScreenRecording","RemoteSession","Reminder","NightLight","Dnd"]' --json
```

To undo it and show every built-in indicator again, set `items` to an empty
list:

```bash
omarchy bar set omarchy.indicators items '[]' --json
```

## Settings

Open the widget's settings from the bar editor, or set them from the command
line:

| Key             | Default     | Meaning                                              |
|-----------------|-------------|------------------------------------------------------|
| `presets`       | `30,60,120` | Comma-separated minutes that right-click cycles through |
| `showCountdown` | `true`      | Show the time left next to the mug                   |
| `cleanSeconds`  | `60`        | How long clean mode lasts (10–600 seconds)           |

```bash
omarchy bar set elvisgastelum.stay-awake presets "15,45,90"
```

## Make targets

```text
make install    Install from GitHub and put it on the bar
make update     Pull the latest version of the installed plugin
make uninstall  Remove the plugin
make enable     Put the widget on the bar
make disable    Take the widget off the bar
make test       Run the model tests and check the JSON files parse
make validate   Validate the manifest against Omarchy's plugin schema
make check      Run test and validate
make dev        Copy this working tree over the installed plugin and restart the shell
```

`make test` needs `node` and `jq`.

## How it works

Omarchy doesn't give bar widgets direct access to its idle service, so this
plugin uses the public interface:

- It changes state with `omarchy-toggle-idle stay-awake|allow-idle`.
- It reads state from the file the idle service itself watches:
  `~/.local/state/omarchy/indicators/stay-awake`.
- It stores a timer's deadline in
  `~/.local/state/omarchy/elvisgastelum.stay-awake/timer`.
- Clean mode keeps its state in
  `$XDG_RUNTIME_DIR/elvisgastelum.stay-awake/clean`, which is cleared on
  reboot, and disables keyboards with `hl.device({ enabled = false })`, which
  a Hyprland reload also undoes.

## License

MIT
