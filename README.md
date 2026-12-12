# Forged Forever Fishing Companion

A small fishing helper for World of Warcraft Forever: one key to fish with, and nothing else.

- **Cast/Reel in:** press the key to cast Fishing; press it again while fishing to reel in the
  bobber.
- **Fishing pole:** with no pole on, the key first equips the best pole from your bags. Your
  weapons go back on 15, 30 or 60 seconds after your last cast (or never), and at once if
  combat starts.
- **Lures:** with no lure on the pole, the key first applies the best lure from your bags that
  your fishing skill allows.
- **Loot:** the catch goes straight into your bags, even with the game's Auto Loot off. Other
  loot opens the loot window as usual.

So from a weapon in hand to a line in the water takes up to three presses: pole, lure, cast.
The key does nothing in combat.

## Install

Copy the `Forged_ForeverFishingCompanion` folder into the Forever client's `Interface\AddOns`
folder and enable it on the character select screen.

## Settings

*Esc > Options > AddOns > Forever Fishing Companion*, or type `/ffish`.

- **Key:** click the **Cast/Reel in** field and press a key, with Shift, Ctrl or Alt if you
  like, or a mouse button. Escape cancels, right-click removes the key. The key is also in
  *Options > Keybindings > Forever Fishing Companion*.
- **Fishing pole:** equip the best pole from your bags (on by default), and when to put your
  weapons back: never, 15 s (default), 30 s or 60 s.
- **Lures:** apply the best lure from your bags when the pole has none (on by default).
- **Loot:** loot fish automatically (on by default).

The settings are shared by all your characters. Each character remembers its own weapons to put
back.

## How reeling in works

While you fish, the addon turns on the game's interact key targeting for the bobber and binds
your key to *Interact With Target*. Both are put back once the catch is looted.

## Author

Developed by Chromag316. Questions, bugs and ideas: open an issue on
[GitHub](https://github.com/chromag316/Forged_ForeverFishingCompanion/issues).

## License

MIT. See [LICENSE](LICENSE).
