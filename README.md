# DEAD COVER

**10-Min 2D Survival Battle Royale** — built in **Godot 4.8** (`GL Compatibility` renderer), optimized for **1 GB RAM Android phones**.

## Download APK
Download **`dead-cover.apk`** (`arm64-v8a` + `armeabi-v7a`, signed debug build) from the [Releases](../../releases/latest) page.

## Features (v1.0.0 — Phase 1)
- **4–6 Teams × Max 4 Players** (Pure Solo or Bot Teammates; stronger Enemy Bot teams: `Normal` / `Strong Bot` / `Elite Beast`)
- **Exact 10:00 Day / Night Bombing Cycle:**
  - `4:00` Day 1 → `0:30` Shaam (Siren Warning) → `1:00` Night **BOMBING** → `0:30` Bhor (Dawn) → `4:00` Day 2
- **Overhead Cover System:** Hide inside **Houses** (fading roofs), **Parked Buses**, **Cars**, or **Bus Stop Sheds / Chhatris** (`SAFE` green vs `EXPOSED!` red HUD indicator)
- **Headshot-Only Bomb-Proof Zombies:** Random spawns (even during bombing & fights), **claw scratch (`punja`) causes infection**, **Antidote cures it**, zombies drop loot, **2 zombie kills = +1 kill score**
- **Knock → Pause-on-Touch Revive → Live Spectate:** 10s bleed-out bar pauses while a teammate revives (5.5s → wakes up at low HP)
- **Anti-Teaming Rule:** Non-fighting nearby enemies lose HP slowly until they fire
- **Custom SFX & BGM Pack:** 26 mono OGG audio assets (`276 KB` total)
- **Planned Updates:** Phase 2 (Wi-Fi / Hotspot LAN), Phase 3 (Online Room-Code Multiplayer), Quick Mode, 3D Graphics Mode

## Build From Source
```bash
godot --headless --path . --export-debug "Android" build/dead-cover.apk
```
