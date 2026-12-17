# Mochi Frogs: Creative Pack and Launch Checklist

**Game:** Mochi Frogs (Roblox collector simulator)
**Mascot:** Mochi, a chubby round pastel-pink frog with huge glossy eyes, blush cheeks, and a tiny strawberry worn as a hat.
**Promo codes:** `FROGLUCK` (TikTok 1), `SECRETFROG` (TikTok 2), `MOCHIWIN` (TikTok 3). Each gives 500 coins + 1 free Rare egg, once per player.

Files: put art in `art/`, music in `audio/bgm_loop.mp3`, and video clips in `tiktok/clips/` using the exact names below.

---

## WAVE 1A: Gemini image prompts

### 1. Mascot: 4 variations (pick one and save it as `art/mascot_ref.png`)
> Stylized 3D render of an original cute mascot character: "Mochi", a chubby, perfectly round pastel-pink frog, squishy like mochi, with huge glossy black eyes with white sparkle highlights, soft pink blush cheeks, a tiny pale-pink belly, and a small shiny red strawberry with a green leaf worn on top of its head like a hat. Front-facing, full body, standing, symmetrical, arms at its sides, simple clean silhouette, soft vinyl-toy material, smooth subsurface shading, Pixar-meets-Roblox style. Isolated on a flat solid pure white background, no shadow on the ground, no text, no props, centered, high detail. Generate 4 variations: (A) happy closed-eye smile, (B) big open-mouth grin, (C) determined little frown, (D) blushing shy smile.

**Pick for 3D conversion:** choose the most symmetrical variation with the cleanest silhouette and no overlapping limbs. Usually that's A or D.

### 2. Square game icon (1:1), using `mascot_ref.png` as reference
> Roblox game icon, 1:1. The exact frog character from the reference image, large and centered, jumping toward the camera with an excited open-mouth grin, surrounded by glowing gold coins and pink pearls bursting outward. Bright saturated sky-blue to pink radial gradient background with light rays. Bold chunky 3D bubble title text "MOCHI FROGS" at the bottom, white letters with a thick dark-purple outline and pink drop shadow. High contrast, readable at small sizes, no other text.

### 3. Thumbnail (16:9)
> Roblox front-page thumbnail, 16:9. High-contrast action scene on a sunny floating grass island: the frog character from the reference (large, left third) hugs a giant cracking golden egg that leaks rainbow light. Behind it, a crowd of different colored frog variants (green, blue, purple, gold with a crown). On the right, a glowing pink "SECRET 1/1000" frog with a crown and halo. Bold 3D text "MOCHI FROGS" at top center and "1 IN 1000 SECRET!" at bottom right in yellow with a black outline. Saturated colors, cinematic rim lighting, no small text.

### 4. Five skin cards (same framing for all; change only the theme line)
> Collectible card, 3:4 portrait, rounded corners. The frog character from the reference, centered, full body, same pose and framing on every card, with a themed aura and background: **[THEME]**. Card title at the bottom in bold 3D text: "[NAME]". Clean, glossy, consistent lighting.

| NAME | THEME |
|---|---|
| CYBER | neon cyan circuit lines glowing on its skin, holographic grid floor, cyan and magenta rim light |
| GALAXY | skin filled with purple-blue nebula and stars, floating in space with tiny planets |
| LAVA | glowing orange cracks like cooling magma, ember particles, dark volcanic background |
| DIAMOND | faceted crystal skin, sparkles and light refraction, icy white-blue background |
| SHADOW | dark purple-black smoky skin with glowing violet eyes, swirling shadow mist |

Upload the cards to Roblox (Creator Hub → Development Items → Decals/Images), then paste each `rbxassetid://…` into the `Image` field for that skin in `ReplicatedStorage.Shared.MonetizationConfig`.

### 5. Music: Lyria 3 (30s loop), save as `audio/bgm_loop.mp3`
> 30-second seamlessly loopable upbeat background music for a cute mobile collecting game. 120 BPM, bouncy marimba and plucked ukulele lead, soft synth bass, light claps and shaker, playful glockenspiel sparkles on the off-beats, happy major key, no vocals. Energetic but not harsh, suitable to play under voiceover. The ending must flow back into the start with no fade.

To also use it in-game, upload it as an Audio asset and play it from an AudioPlayer at about 0.3 volume.

---

## WAVE 3 checkpoint: free 2D→3D (about 1 minute)
1. Open the **TRELLIS.2** or **Hunyuan3D** Space on Hugging Face and upload `art/mascot_ref.png`.
2. Export a **textured, low-poly `.glb`** (decimate to about 10–20k triangles if there's an option).
3. In Studio, use **File → Import 3D** and choose the glb. Keep "Import textures" on.
4. Rename the imported model to **`MascotModel`** and move it into **`ReplicatedStorage/Assets`**.
5. Done. Every frog now clones this mesh automatically and keeps its baked texture. Rarity crowns, halos, glows, particles, and skin auras layer on top. No code changes needed. Playtest and hatch an egg to confirm.

---

## WAVE 4A: TikTok setup
- **Handle:** `@mochifrogs.rbx` (backups: `@mochifrogsroblox`, `@mochi.frogs`)
- **Bio:** `🐸 Mochi Frogs on Roblox | hatch the 1/1000 SECRET frog | codes in pinned comments 👇`
- **Avatar:** `mascot_ref.png`, cropped to a circle on the face, on the pink gradient from the icon.
- ⚠️ **Post from an aged account** that has some watch history. A brand-new account often gets stuck at around 0–200 views. Warm a new account up for 2–3 days first by scrolling and liking Roblox content.
- The scripts, captions, and pinned comments are in `tiktok/scripts.json`. Post ~24h apart, 6–9pm local time.

---

## WAVE 4B: video clip prompts (9:16, image-to-video, reference = `mascot_ref.png`)

Every prompt starts with: *"Vertical 9:16, stylized 3D Roblox-style render, the exact pink strawberry-hat frog from the reference image, bright saturated colors, sunny floating grass island. 2 seconds."*

### Gemini (priority clips: hooks and payoffs, 5 total)
| file | motion prompt |
|---|---|
| v1_s01.mp4 | The frog sprints straight toward the camera in a panic, eyes huge, legs a blur, until its face fills the frame. Behind it, a giant shadowy hand reaches for a pile of eggs. Fast push-in and camera shake. |
| v1_s08.mp4 | A golden egg on a pedestal cracks with beams of rainbow light, explodes into sparkles, and reveals a glowing pink frog with a gold crown and halo. Slow-motion pull-back, then a light flash. |
| v2_s01.mp4 | The frog bounces straight at the camera, juggling and dropping a towering stack of eggs that tumble around it. Whip-pan push-in until the eyes fill the frame. |
| v2_s08.mp4 | Egg #101 cracks. Its shell bursts outward in slow motion, and a rainbow pillar of light shoots up as the crowned secret frog rises out. The camera orbits 90 degrees. |
| v3_s08.mp4 | Close-up: a tiny crown materializes over the frog's head in a burst of gold particles. Its eyes sparkle and it does a proud little hop. The camera tilts up heroically. |

### Grok (B-roll batch: paste one per generation)
```
v1_s02 | The frog skids to a stop and turns back to the camera, terrified. Behind it, a shadowy "egg thief" silhouette runs off with an egg sack. Quick zoom.
v1_s03 | A tiny lonely frog sits alone on an empty grass plot while other plots nearby are full of glowing frogs. Slow push-in, sad lighting.
v1_s04 | The frog holds up three small gold coins, looks at the camera and shrugs. The camera holds still. Comedic.
v1_s05 | The frog's plot empties as its eggs and coins get sucked away by a swirling vortex. The frog grabs at them and misses. Dutch angle.
v1_s06 | Wide shot: a completely empty grass plot with a single tumbleweed rolling past the sad frog. Slow dolly out.
v1_s07 | Extreme close-up of the frog's hand placing one last gold coin into a slot. A drumroll-tension zoom on its sweating face.
v1_s09 | A crowd of other frogs runs toward the camera, all reaching for the glowing crowned secret frog, which strikes a pose. Fast push.
v1_s10 | The frog winks and points at the camera, then confetti and coins rain down. The hero shot holds for the end card.
v2_s02 | Rapid montage: the frog cracks egg after egg and each one pops out a plain grey frog. A deadpan stare at the camera.
v2_s03 | Three plain grey frogs pop out of eggs in a row, boop boop boop. The camera pans across them.
v2_s04 | Other frogs point and laugh at the main frog, rolling on the ground. Quick push-in on the main frog's annoyed face.
v2_s05 | An egg labeled 99 cracks and a grey frog pops out. The main frog face-palms. Static shot.
v2_s06 | An egg labeled 100 cracks and a grey frog pops out. The main frog collapses dramatically onto its back.
v2_s07 | The frog shakily holds an egg labeled 101 up to the camera with trembling hands. Slow push-in, heartbeat tension.
v2_s09 | The laughing frogs from before freeze in shock, jaws dropping, as the camera whips to the glowing crowned frog.
v2_s10 | The frog and its new crowned secret frog dance side by side as coins rain down. Hero shot.
v3_s01 | The frog charges straight at the camera, arms waving, yelling, with a huge rolling egg chasing it. Fast push-in and shake.
v3_s02 | A glowing green REBIRTH button pulses on screen. The frog's paw hovers over it, hesitating. Close-up.
v3_s03 | A row of shiny golden legendary frogs with crowns strut past the camera like a runway show.
v3_s04 | The camera pans down to a tiny, slightly derpy plain frog that smiles awkwardly. Comedic hold.
v3_s05 | A rebirth flash of light sweeps away all of the frog's coins and its counter spins to zero. Its jaw drops.
v3_s06 | A coin counter showing 0 with the sad frog sitting next to it. Slow zoom out.
v3_s07 | The frog walks up to a golden egg on a pedestal in slow motion, with determined eyes and dramatic wind.
v3_s09 | A crowd of frogs gathers around the crowned frog's plot, all staring in awe with sparkles. Crane shot rising up.
v3_s10 | The frog points at the camera and winks while its crowned frog sparkles beside it. The hero shot holds for the end card.
```

## WAVE 4C: assemble the videos
```bash
cd roblox-sim-project/tiktok
.venv/bin/python assemble_tiktok.py --dry-run          # lists any missing clips
.venv/bin/python assemble_tiktok.py                    # renders out/tiktok_1..3.mp4
```

---

## CREATOR HUB: paste these before you publish
Creator Hub → Mochi Frogs → **Monetization**. Paste each ID into `ReplicatedStorage.Shared.MonetizationConfig`. While an ID is `0`, its item shows "SOON" in the shop and can't be bought.

| Type | Name | Suggested price | Config field |
|---|---|---|---|
| Game Pass | 2x Cash | 199 R$ | `Passes.Cash2x.Id` |
| Game Pass | Auto-Collect | 149 R$ | `Passes.AutoCollect.Id` |
| Dev Product | Coin Pack | 49 R$ | `Products.CoinPack.Id` |
| Dev Product | Luck Boost (15 min) | 79 R$ | `Products.LuckBoost.Id` |
| Dev Product | Rebirth Skip | 99 R$ | `Products.RebirthSkip.Id` |
| Dev Product | Cyber Skin | 49 R$ | `Skins[1].Id` |
| Dev Product | Galaxy Skin | 49 R$ | `Skins[2].Id` |
| Dev Product | Lava Skin | 49 R$ | `Skins[3].Id` |
| Dev Product | Diamond Skin | 49 R$ | `Skins[4].Id` |
| Dev Product | Shadow Skin | 49 R$ | `Skins[5].Id` |

Also before publishing:
- [ ] **Game Settings → Security → Enable Studio Access to API Services.** This is required to test saving in Studio. Live servers save regardless.
- [ ] **Places → Max Players = 6.** There are 6 plots. A 7th player would get "Server full - no free plot".
- [ ] **Maturity questionnaire:** declare **paid random items**, because eggs can be bought with coins and coins can be bought with Robux. Test with **Test → Player Emulator** in a restricted region. The Coin Pack and Luck Boost cards hide themselves there, and the server refuses them.
- [ ] **Data Stores Manager → RTBF Deletion:** add the template `User_{UserId}` for store `MochiFrogs_v1` (scope `global`).
- [ ] Upload the icon and thumbnail. Set the skin card `Image` IDs.
- [ ] **Code attribution:** Creator Hub → Analytics → Custom Events → `PromoCodeRedeemed`, broken down by Custom Field 01. That field holds the code, so you can see which TikTok drove installs. Exact totals are in DataStore `PromoCodeTally` (keys are the code names).
