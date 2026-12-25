# Harbour town

A calm idle game about a small Hanseatic harbour, made with Godot 4.7.2 for Android (iOS later).

| Path | What it is |
| --- | --- |
| `data/balance.json` | All prices, times, rates, research and goals |
| `data/texts.json` | All texts, English and German |
| `src/sim.gd` | The rules, without graphics |
| `src/map.gd`, `src/pen.gd` | The map and its placeholder art |
| `src/ui.gd`, `src/overlay.gd` | Sheets and dialogs, labels on the map |
| `src/main.gd` | Time, saving, camera and taps |
| `art/pack/` (not in the repository) | Pictures from the CraftPix pack "Free Poison Swamp", recoloured by `tools/make_pack_art.py`. The pack itself must not be passed on, so every checkout has to create them from the downloaded pack; without them the game draws its own art |
| `build_time` in `data/balance.json` | Building time: `first` seconds × level^`power`. Carriers are hired at once |
| `src/sound.gd`, `audio/` | Music, ambience and sounds, made by `tools/make_audio.py` |
| `src/ads.gd` | The only place that knows about ads. It shows a test window for now |

## Tools

```
godot --headless --path . -s tools/test_rules.gd               # rule checks
godot --headless --path . -s tools/play_week.gd -- 10 noads 1  # simulated player: days, ads or noads, seed
HOME=/tmp/test godot --path . -s tools/test_touch.gd           # touch and save test, overwrites the save
HOME=/tmp/test godot --path . -s tools/shots.gd -- /tmp        # screenshots
tools/build_android.sh                                         # test APK in build/
```

`android/debug.keystore` only signs test versions, so that updates install over each other. The store version needs its own secret key, which must never be committed.

## Differences from the design document

- Part of every delivery is set aside for research and ships, so no order can wait forever.
- Stages follow buildings, not research: farm and bakery for stage 2, cooper and salt house for stage 3.
- Research goods also arrive while the player is away.
- "Trade contacts" is a repeatable project once all research is done, so books stay useful.
- From the second harbour on, a harbour must earn a target sum before the next one can be founded.
