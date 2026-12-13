# Bellwater Cove

## My game brain
Before designing or changing anything in this game, read the game-brain repo
(rclogos44-svg/game-brain): CLAUDE.md, taste.md, rules.md and this game's page in games/.
Follow its rules. Save anything meaningful I say about quality there, as its CLAUDE.md says,
rebuild galaxy.html, and push.

## Playtest
`tools/playtest/run.sh [out_dir] [parts...]` plays the home island on a virtual screen (tools/playtest/play.gd): fixed views
(wharf by day, dusk and night, jetty, beach, lookout, woods, slipway, sea cave and rocky point by boat), then scripted controls:
walking, jumping (also while running), the hotbar (rod, which toggles to empty hands; map; backpack), casting, a bite, the reel
and the fish going into the cooler, pond and creek fishing (freshwater fish only; the creek runs from the hilltop pond down to the sea), crossing the footbridge, the painted signs,
the journal, every shop (buying a lure and a paint, the pet and clothes cards, the Sprint button), the shack, cooking at the grill in its yard (cooked fish show in the backpack), the shack plans (digging the basement, putting fish in the aquarium, decorating, the shark tank), feeding Old Tom and doing his favour for the pearl spoon, a favour locked by level, the fish house bench and selling,
buying a boat and its tow-truck launch, boarding, sailing and docking, and touch. It prints only problems plus PASS or FAIL.
Parts: views walking hotbar fishing shops shack bench boat touch (default all; the full run takes about 4 minutes).
`tools/playtest/island_views.gd OUT [hour] [views]` renders free-camera stills of the island alone, for a quick look at models.

Code: `main.gd` (the game: walking, boat, doors, shops, fishing, cooking, levels, the islanders' favours (FOLK), saving), `world.gd` (island, sea, light, doors, signs, folk),
`island_map.gd` (ground, decks, water, casting), `hud.gd` (hotbar, reel, map/backpack/journal panels, shop card),
`shop_room.gd` (walk-in shops), `cabin.gd` (the shack inside, with the plans easel, decorations, and the basement aquarium; builds are main.gd BUILDS), `cleaning.gd` (the bench), `touch.gd`, `fish_catalog.gd`
(fish, lures with Grip, colours with Luck, the charm, dish names), `circle_reel.gd` (the reeling minigame: keep it unchanged).
Models are built in code: `tools/home_island.py` (the home island, its buildings, `home_island_map.json` for walking),
`tools/island_shops.py` (boat, pet and clothes shop rooms, lures, paint jars, pets, clothes, the truck and trailer),
`tools/tackle_shop.py` (the lure shop's room), `tools/sea_life.py` (newer fish), `tools/freshwater.py` (creek and pond fish), `tools/fleet.py` (boats, coolers, knife),
`tools/townsfolk.py` (people), `tools/shack_things.py` (the stove (unused since cooking moved outside), the yard grill, plans easel, decorations, basement room and the three tank sizes); `tools/model_bay.py` holds the shared Model class (don't run it: it rewrites many glbs).
Then `tools/item_portraits.py [names]` for fish pictures. The old Brindlemouth town and isles are in git history before the island restart.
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
