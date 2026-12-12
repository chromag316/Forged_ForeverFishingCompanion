# Forged Forever Fishing Companion

A small fishing helper for World of Warcraft Forever: one key to fish with, and nothing else.

- **Cast/Reel in:** bind a key on the addon's settings page, or in
  *Options > Keybindings > AddOns*. Press it to cast Fishing; press it again while fishing to
  reel in the bobber.
- **Fishing pole:** with no pole on, the key first equips the best pole from your bags. Your
  weapons go back on 15, 30 or 60 seconds after your last cast (or never),
  and at once if combat starts.
- **Lures:** with no lure on the pole, the key first applies the best lure from your bags that
  your fishing skill allows.
- **Loot:** the catch goes straight into your bags, even with the game's Auto Loot off. Other
  loot opens the loot window as usual.

So from a weapon in hand to a line in the water takes up to three presses: pole, lure, cast.

The key does nothing in combat. Settings are in *Esc > Options > AddOns*, or type `/ffish`.

While you fish, the addon turns on the game's interact key targeting for the bobber, binds your
key to *Interact With Target*, and puts both back once the catch is looted.

## Install

Copy the `Forged_ForeverFishingCompanion` folder into the Forever client's `Interface\AddOns`
folder and enable it on the character select screen.

## License

MIT. See [LICENSE](LICENSE).
