# Bellwater Cove

## My game brain
Before designing or changing anything in this game, read the game-brain repo
(rclogos44-svg/game-brain): CLAUDE.md, taste.md, rules.md and this game's page in games/.
Follow its rules. Save anything meaningful I say about quality there, as its CLAUDE.md says,
rebuild galaxy.html, and push.

## Playtest
`tools/playtest/run.sh [out_dir]` renders fixed views (day, dusk, night, low and high camera, islands,
journal, cabin, the pier ramps, the cooler on the skiff and ashore, open and closed) to PNGs, scripts the controls
(right-drag look, rod, casting, fish clicked and dragged into the cooler, the cooler opened and fish taken out, eating),
checks that nothing stands on the walkways, and plays Brindlemouth (the mainland town: jetty, tackle shop baits
and coolers, boatyard, and scaling and filleting a fish at the fish house bench), and prints only problems plus PASS or FAIL.
`tools/playtest/quick.gd` renders just the town and the bench, for a fast look.
Models are built in code: `tools/model_bay.py` (first harbor), `tools/sea_life.py` (newer fish), `tools/town_bay.py`
(the Italian-style town, its terraces and church, booths and the tackle shop door), `tools/isles.py` (Gull Rock, Chapel Isle, the Pine Key camp, Lantern Point's bench), `tools/townsfolk.py` (people in the square), `tools/tackle_shop.py`
(the tackle shop's room and bait displays), `tools/fleet.py` (boats, coolers, knife), `tools/town_clearing.py` (clears hills behind the town);
then `tools/item_portraits.py` for the hotbar pictures, and `tools/cooler_portraits.gd` (run in Godot under xvfb) for the coolers'.
`tools/playtest/look.gd` renders town views and walks into the tackle shop, for a quick look.
`tools/playtest/aerial.gd OUT [hour] [views]` renders free-camera stills (town, quay ends, isles, night bay); `door.gd` close-ups of the shop door; `gait.gd` the walk cycle from the side.
`tools/playtest/board.gd OUT [ids]` lays catches on the fish house board (whole, then half scraped), for a look.
It needs Godot 4.7 (set `GODOT`) and xvfb. After changing a model, run `godot --headless --path . --import` first:
the playtest runs the game directly and would otherwise use the old import.

## Every update: push to main and publish
(owner, 2026-12-09) After every update, once the playtest passes, push it to main and publish it to the site
(https://rclogos44-svg.github.io/gpt-fishing-game/) without asking.
1. Merge the work into main and push main.
2. Export the pack with the Godot build that matches the site's `index.wasm` (4.7.2):
   `godot --headless --path . --export-pack "Web" bellwater-<main commit>.pck`.
3. On the gh-pages branch, add that pack (keep the old ones), point `mainPack` and its `fileSizes` entry
   in `index.html`'s `GODOT_CONFIG` at it, commit and push gh-pages.
4. Load the published page once to check that it starts.
