# Plan

What comes next, from 150 questions answered on 15 December 2026. Work in big chunks, in this order.
Push to the private GitHub repo after each finished part. 60 fps comes before looks.

## 1. LAN multiplayer (done, except night, police and new weapons: they come with their own parts)
- Up to 4 players; one hosts, the others find the game in a list. Optional password. Joining only at the start, from a lobby.
- Free play together, and together against the police. The game ends when the host leaves.
- The host sets: day or night, police, allowed weapons, number of people, whether players can hurt each other, what happens when a player dies.
- Players pick a character and clothes. Names above heads, text chat, hands up, dance. Scoreboard only at the end.
- Bodies, limbs and wounds match on every PC; small drops may differ. Everyone uses their own gore settings and agrees to the 18+ warning.
- Photo mode is off in multiplayer.

## 2. Gore (done; the shotgun and falling walls come with stages 4 and 7)
- Start with bodies cut in half: by rockets, the shotgun up close and falling walls. The top half sometimes still crawls.
- Exploding heads, with a different result each time. Guts as real ropes that hang and drag. Broken bones.
- Wounded people crawl away, hold the wound and bleed out in about 15 seconds. Knee, shin, foot and spine hits take the legs away.
- Blood: drops run down the screen, about 10 bloody footprints that get lighter, drying from the edges inwards.
- Clothes tear into hanging pieces. Sounds of dripping blood and bodies hitting different grounds.
- You bump into bodies instead of walking through them.

## 3. Graphics and speed (done; lamp shadows and occlusion between streets come with stage 7)
- FSR 2. Occlusion culling, and LODs for people, rooms, gore, props and lamp shadows, with a distance slider. People out of view keep living, cheaply.
- Bounce light: SDFGI or screen only, in the settings. AO stays as it is. More reflection probes.
- Light beams, depth of field when aiming, lens dirt and flare. Natural colours. The field of view stays.
- Light shining through skin. Bricks and paving with depth, real bullet holes, puddles of water. Wind, birds, falling leaves.
- FPS counter switch. Quality is never lowered by itself.

## 4. Weapons (done)
- Pump shotgun, AK-style full-auto rifle, flamethrower (about 6 m), and a silencer to screw onto the pistol (heard up to about 15 m).
- Right click aims down the iron sights. Realistic recoil, endless ammo, small dot crosshair, number keys.
- People on fire run around; rolling or helpers can put it out.

## 4b. More realistic blood (done; from 20 questions on 17 December 2026)
- Everything looked fake: flying drops, puddles, stains on clothes, splats on walls. Dark red, as thick as real blood, medium shine, realistic amounts.
- Wounds: neck and thigh spurt, the belly leaks slowly. The heart races first, then gets weaker and stops.
- In the air: a mix of mist, drops and stringy blobs. Splats like at a crime scene: stretched drops that point away from the shot. On walls and windows thin streams run down and slowly stop.
- Puddles follow the gaps between the bricks and run downhill, and flow together into one. Big ones get dark clots and a clear yellowish edge. Dries in a few minutes, brown and dull from the edges.
- Clothes soak slowly first, then drip off the edges. On skin: streams that follow the shape, blood from nose and mouth, bloody hands from holding a wound, smears where skin touches something.
- Crawling or dragged bodies leave a streaky wet smear with hand prints. Shoes stay red after stepping in blood (no splashes or ripples).
- On you: only drops on the screen; hands and gun stay clean.
- 60 fps comes first: old blood far away gets simpler.
- Bullet holes show every layer of the body. Birds can be shot: a little blood and some feathers.

## 4c. Interiors (moved forward: asked for on 17 December 2026): done
- The cafe, grocery store, pharmacy and apartments of stage 7, with doors, working things and goods that break.

## 4d. Raids (asked for on 17 December 2026) - done
- The houses have two to five storeys with stairs. People, walls, doors and furniture are solid.
- Most buildings become apartment houses. People live in the flats: they cook, eat, watch TV, phone, wash, sweep and sleep.
- The doors of the flats are locked: kick them in, or shoot the lock. People at home hide, put their hands up or run.

## 5. People (done; hats do not fall, they are part of the models)
- **How people move is the most annoying thing now:** better walking, running and falling, and more walking styles.
- They should seem alive: routines, jobs, relationships, noticing things. They sit, shop, eat, drink and look at phones.
- They hide (in buildings, behind cars and trees, under tables, behind locked doors), beg, and help the wounded, which sometimes works. Crying, peeking and blood trails give them away. Spare somebody who begs and they run.
- Scared by a gun in your hand, shots, blood and bodies. Angrier each time you bump into them.
- Faces: moving mouths, fear, pain, dead stare; eyes follow you. Better hair. Hats, glasses, bags and phones fall.
- About 12 very realistic British voices, made for free on this PC; swearing only when scared or hurt. Subtitles above heads.
- Afterwards people come back slowly, workers clean up, memorials appear.

## 6. You and the police: done (17 December 2026)
- Police can be switched on. They come only when somebody phones them (message on screen), in cars, with pistols, and are easy. Hide or win to end it. An ambulance comes when it is calm.
- Your health heals in 10 to 15 seconds. Red edges, heartbeat, fading colours, flinching. When you die: a fresh town.
- Whole body visible, realistic camera movement, crouching, climbing over things. Doors open by shooting the lock.

## 7. Town: done (17 December 2026)
- One ring of streets with alleys, a parking lot and a gas station. Detailed places everywhere, like in Hitman (its look and feel only: no targets, disguises or suspicion meter).
- Cafe, grocery store, pharmacy and apartments to enter, with people working, shopping and hiding. Light switches, TVs, radios, taps, cookers and small objects work.
- Parked cars with alarms, glass, tires and doors that fly off. Windows, lamps, benches, bins and walls break; rockets leave holes you can walk through.
- Night, picked in the menu: dark corners, flashlight, neon.

## 8. More maps (asked for on 17 December 2026; after the new blood and the menu): done
- A map picker in the menu, also for playing with friends.
- First: an abandoned hospital with dark hallways, flickering lights, operating rooms and a morgue. It shares dirty tiles and bad light with the menu.
- Then: subway station, shopping mall, old factory, night street with rain and neon.

## Along the way
- The song "Bring Me To Life" from the Downloads folder: in the menu, and in the game from the first shot to its end, with a switch in the settings. **Never put it on GitHub.**
- (done) Dark horror menu, right after the new blood, with the feeling of Saw (own room, nothing copied): filthy tiled bathroom, one flickering tube light, sickly green and yellow, rust, blood running down the tiles, anatomy drawings, dripping water and a humming lamp, buttons scratched into the wall.
- Photo mode: free camera, stepping through time, filters and blur.
- Settings: own keys, controller, voice volume, a switch per kind of gore. Statistics are saved.
- Later: an .exe.
- Not wanted: game modes other than free play, cars to drive, more people in town.

## 9. Optimising and details (answers of 17 December 2026): done
- 1 looks and fps first. 2 RAM: whatever it needs (only fix the waste). 3 loading 10 s is fine. 4 loading screen: dripping blood bar.
- 5 steady 60 fps. 6 no automatic lowering. 7 presets Potato to Ultra. 8 slow with lots of blood. 9 about 40 people. 10 newest 20 bodies stay.
- 11 blood stays until rain or cleaners. 12 keep blood detail. 13 small things half-size textures. 14 full people up to about 50 m.
- 15 upstairs flats load when entering, lit windows faked. 16 up to 6 GB on disk.
- 17 bloody steps: wetter sounds, longer prints. 18 blood soaks and spreads in clothes. 19 blood on hands/gun only from up close. 20 wash at taps, red water.
- 21 bleeding slows and clots. 22 dead: pale, stiff, flies. 23 more work on arms/legs, chest/belly, face/jaw. 24 leg hit: limp, then fall.
- 25 hands press on the actual wound. 26 wounded call names of friends, who come running. 27 walls: long drips and splash shapes. 28 blood on everything (furniture, food, glass).
- 29 drag bodies, with a trail. 30 hide bodies in bins and cupboards. 31 glass cracks first, bloody shards. 32 slow motion for special kills: always.
- 33 birds fly better (flocks). 34 rain thins and washes blood away. 35 workers with mops. 36 more varied gore sounds.
- The user left at question 36 and said: make all this, do all stages until the full game is finished.

## 10. The 140 answers (17 December 2026)


Asked for directly: a knife, the game should look better and run better.

- Knife: switchblade, only stabs, quiet takedown from behind, cuts exactly where you hit, next number key, endless throwing, stays bloody; some people fight back when they see it.
- Looks worst: hands and weapons (hands, guns, grip and moves), light (outside flat, inside fake), buildings and streets (roads, walls, more different houses).
- Style: body camera (off / light / strong in settings), overlay with date and REC can be switched. Gun moves freely before the camera turns. Gloves or bare hands in the menu. Always sunny.
- Speed: bad with blood or bodies, loading and explosions. Always 60 fps. 10 bodies stay, blood stays a few minutes, simpler smoke. Loading: "idk" -> load while in the menu.
- Weapons: sniper, SMG, machine gun, revolver; grenade (normal), baseball bat, spiked bat, axe, chainsaw. Parts: sights, torch and laser, silencers, bigger magazines. Ammo: choose in settings. No jamming. Real recoil. Bullets go through thin walls. Echo and ringing ears indoors. Weapon wheel. No picking up from the ground. Things around you as weapons: many. Punching.
- People: fight back, daily life, talk to you (hello, get down, give me your money, go away). 40 people. A few carry guns. Gang members. No money.
- Police: work as a team, difficulty in settings, no stars.
- Cars: drivable, view from the seat, pistol out of the window, dents and parts fall off, people fly when hit; a few cars in traffic.
- Maps: skyscraper, hotel. Town a lot bigger, with police station, restaurant, bank.

### 57 to 104
- Skyscraper: offices, working lifts, roof, building site, 20+ floors. Hotel: modern and rich.
- Bigger town: main road, poor area, park with lake, houses with gardens. Simpler far away, plus haze. Most houses can be entered (insides load when near).
- Bank: hostages (shield, walk along, let go), blow up the vault, alarm. Police station: wake up in a cell, attack it, open the cells.
- No missions. Modes: play as a cop (free patrol, one partner), zombies (waves, mostly slow, some fast). Friends: free play only, same network, player count as now, Discord for talking.
- Character: tattoos and gloves. Climb through windows. A little tired from running. Bandages to heal. Hurt: shaky aim, blood on your hands.
- Blood is great already, leave it. Bodies fall more naturally. Gore sounds as they are now. Axe, chainsaw, sniper, machine gun and cars take limbs off.
- People look good enough; walking and running away look wrong. A few puddles. CLOUDY light (replaces always sunny). Lamps on inside. Eyes adapt only a little.
- Air: dust in rooms, gun smoke, leaves and paper. Own words: "do glass sims for car windows and apartment windows ETC and do gun smoke sim so it smokes after firing (at the barrel)". House glass: hole and cracks, then shards. Car glass like real cars. Shards just lie there. More shots, more barrel smoke; only the machine gun glows.
- Walls: sparks on metal, holes you see through, pieces break off. Shells bounce and stay a few minutes. Doors break bit by bit, TVs and lamps break. No collapsing houses.
- Gang warns you first. People punch, grab the weapon arm, throw things. Daily life: home, going out, working, driving.
- Own words: "the voices dont sound real FIX".

### 105 to 140
- Voices: real recordings (free) for screams and shouts, better AI voice for talking. Now: no feeling, robot, weird lines, too often the same. More birds and wind.
- Music only in the menu. What shows on the screen: choose in settings. No crosshair, use the sights. Paper map on M.
- Body camera: sounds like a small mic, blood on the lens, glitch when hit, shakes when running. Photo mode yes, replay no. Dying: camera falls with you.
- No test room. Fun switches: explosive bullets, slow motion on a key. Statistics with achievements. Own keys (no controller).
- Sniper: real scope that sways, hold Shift. Takedown: short and quick. People only call the police if they saw YOU (a body alone is not enough).
- Arrest: weapon away and hands up, wake up in the cell, break out. Restaurant: sit down and eat, heals a little.
- Cars to drive: normal cars and a motorbike; easy but heavy.
- Free CC0 models and textures from the internet: yes. Game up to 5 GB, RAM below 3 GB. Automatic graphics only as a switch.
- Order: ALL NEW WEAPONS FIRST, then better people (voices, talking, daily life), then looks and speed, driving, bigger town, maps, modes.
- "Just tell me" when a part is done (do not launch it). Test everything before saving. Real .exe after the next big part.
- Name: the user will think of one. Menu: security room, screens show the town live. Small choices are mine, ask for big things.

### Where it stands (18 December 2026)
- Done: all new weapons, knife, glass that breaks like glass, barrel smoke; bumps on clothes, skin, sleeves and walls, worn paint, cloudy sky (switch), body camera (off, light, strong, date and REC), gun ahead of the view, dirty cars, worn roads, cheaper shadows, 10 bodies.
- Open from looks and speed: hitch at the first explosion (about 0.25 s), better hands, more kinds of houses, light inside, loading while in the menu.
- Open sims: shells that stay, sparks, chipped walls, doors bit by bit, TVs and lamps, dust, leaves and paper.
- Next: better people and voices, then cars to drive.

## 11. The 100 answers (18 December 2026): what next, in this order
Already in the work copy: grey dark day (no body camera needed), body camera off by default with a switch at the top of Settings, scrolling menus, graffiti/stains/cracks/leaves/rubbish, people duck and look before running, scared walk, screams and shots no longer pile up.

1. **The Grimtown Butcher** (a calm, methodical killer of our own, inspired by the kind of show the player likes; first to build):
   you play as them; a normal townsperson by day; sedative syringe from behind (they go limp in seconds); plastic-wrapped kill rooms;
   heavy-duty bin bags; take a boat out at night and dump them in the bay; swimming. Stealth: noticed slowly when acting odd,
   running and shooting are heard, darkness hides. A revenge story later (ex-soldier; who did it is a surprise).
2. **People react**: freeze, back away, film you on phones, call the police; take cover, run into shops; some carry guns,
   tackle you when you reload, throw things; fistfights; hurt people crawl away or go into shock; die in real time (minutes, some live);
   witnesses describe you, wanted posters. Walk with a purpose, in groups, at different speeds, stop at windows. Hair that moves,
   eyes that look around. Gangs hanging out on corners; shopkeepers, bin men; arguments, accidents; people go home to sleep.
3. **Darkness and lights**: time of day picked in the menu; pitch-black nights and rooms; fog and storms (thunder, lightning);
   shoot out lamps; flickering lights; car headlights; wind in trees and litter; gun light.
4. **Sounds**: real screams, people talk back; shots echo in streets, louder inside, pops far away, ringing ears; traffic,
   sirens, dogs and birds, TV and music from windows; steps on each surface, clothes, breathing, heartbeat.
5. **Guns and you**: real recoil, no ammo counter (count yourself, key to check the magazine), a dropped magazine loses its
   bullets, bullets go through things, bounce, drop over distance and hit people behind; sway, weight, shake when hurt; no crosshair;
   ammo from a gun shop; screen fades when losing blood; bandages and slow healing; vaulting; hunting rifle.
6. **World**: shoot locks open; furniture, walls, car parts and small things break; fire spreads, smoke fills rooms, houses burn,
   firefighters come; blasts leave deafness, dust and craters. Police slow at first, roadblocks, warnings, cover, surround,
   negotiate; full arrest; lose them by breaking sight. Steal (break in, hotwire) and drive; busy traffic with lights; drivers
   react, pull people out; crumpling crashes, hurt people, fuel fires; bus, bicycle, truck, motorbike.
7. **Bigger town**: a neighbourhood of ~10 streets, every building enterable, lived-in flats; a pub, train station, park, car park,
   back alleys, a harbour for the boat. Normal town, cleaners still clean.
8. **Modes and the rest**: free roam, horror (a masked killer hunts you; fight and escape), story; achievements (story, hard,
   secret, funny); co-op online with a join code; phone in the game (map, news, camera, calls); money from tills and wallets,
   buying; hostages; TV news, newspapers, the town changes; no saves; difficulty = police strength; controller support;
   live menu, loading tips; nothing on screen; head bob; pick up, open drawers, read, sit and lie. First person only.
   Smooth (60+ fps) matters more than looks; loading time does not matter.
9. **Skye (adult, far away, iPhone)**: streams from this PC with Parsec, touch buttons; needs controller support in the game.
   No phone version.

## 12. Optimising (18 December 2026)
Measured: a ~45 ms frame about every 1.5 s even when calm (normal 7 ms); shots add little. Quick fixes already in: voices load behind the loading screen, people hear a shot nearest first, a few each frame.
Answers: measure with NVIDIA Nsight; no fps graph in the game (but Framecheck may show a small corner line while it measures); people react spread out; voices at the start;
flash light without shadows; cap blood/holes/shells (oldest fade); preload all effects; far and unseen people update less; 30 people; routes a few per frame; ragdolls cap 8 (oldest freeze);
FSR 2; shadow quality option; far lights off; occlusion culling; presets Low/Med/High/Ultra; fps cap 60/120/144/none + V-Sync; try DirectX 12 against Vulkan and keep the smoother;
rewrite slow parts in C++ (GDExtension) now; no C#; threads where safe; test the Rapier physics plugin against Jolt; 60 Hz physics with smoothing; sounds capped ~32;
phone stream encodes on a thread; target: steady 60, never dropping. OK to install Nsight and Rapier.

## 13. Framecheck: an optimisation tool for AI agents (own folder Downloads/Framecheck, own private repo)
- A separate program; agents use it as an MCP server. Works for any Godot game; Grimtown first. C++ for the measuring, Python for the MCP server and the report page.
- Data: every frame time, worst 1%/0.1%, each spike with call stack and files loaded; CPU per system and function; GPU per pass (Godot timers and Nsight captures); memory and mid-game loading.
- Runs: recorded scenarios (walk the town, shootout, explosion and fire, every map) and live play, also while the user plays. 30 s, 3 repeats. A "weaker PC" mode.
- Agents can add their own scenarios and packages. One shared database on this PC logs what worked for each project, so the next time starts from the best.
- Packages: switchable changes that could help, and asset-library plugins toggled on and off; hundreds. Plugins are downloaded into a sandbox folder and read first.
- Picking: A/B on the same scenario, then the winners stacked. Rejected when screenshots differ a lot, new errors appear, or the game's tests fail. It suggests; the user approves.
- Edits the real project, but on its own git branch; main changes only when the user approves; the user's uncommitted edits are never touched.
- Report as a web page with charts. First job: find and fix Grimtown's 45 ms spike.

## 14. Sound system (answers, 18 Dec 2026)

- Full sound simulation: walls muffle, sound bends round corners, echoes, delay over distance. **Steam Audio** GDExtension (download approved). Headphone 3D (HRTF) as an option. Reverb per room (small rooms boxy, halls, streets, tunnels).
- Guns: layered (close crack, body, far boom, echo tail off buildings) + ear ringing after close/indoor bangs (option). Silencer for guns. Bullets that miss you: whizz + crack.
- Sounds from free CC0 / royalty-free packs (downloads approved: Sonniss GDC bundles, Freesound CC0). Stored as WAV.
- Ambience: traffic and city hum, nature (birds by day, crickets and dogs at night, wind), crowd murmur, weather.
- Footsteps per surface and per shoe. People hear everything (glass, screams, running, doors, crashes), not only shots. No stealth meter.
- Music: only **your song "Jane" (The Long Faces)**, a local file in `music/` (never on GitHub). From the first kill: slow motion, then it drops at 0:11, loops from 0:11; a switch turns it off. DONE.
- Radios and speakers you can turn on and shoot. Many more voices and lines (Kokoro). More screams per person, matching the injury. Gore squelch stays out. Impacts per material. Melee: whoosh and thuds by target, no squelch.
- Cars: engines that rev, crashes, alarms, radios. Police: sirens with Doppler, radio chatter, megaphone, helicopter.
- Objects: physics impacts by weight and material, doors creak and slam, glass tinkles, bins, bottles and cans.
- You: breathing, heartbeat, clothes rustle, gear rattle. Underwater: muffled, bubbles, boat engine.
- Weather: rain by surface, thunder delay, wind, muffled indoors. 64 sounds at once. Full mixer in the settings.
- No captions. Sound direction arrows as an option. Body cam: cheap mic (clipping, wind, compression).
- Distant screams. No audio on the phone page. Multiplayer: friends' sounds in full 3D.
- Buildings: shops (tills, fridges, bells, café), flats (TV, arguments, music through walls), factory and hospital, pub.
- Explosions: big with debris, glass and car alarms. Animals: real ones later.
- Testing with burner copies. Framecheck measures audio cost too.
- Order: Jane first (done), then the smarter people, then sound. After that: real animals, then optimising and an .exe.

## 15. Graphics (answers, 18 Dec 2026)

Done after the sound system. **DLSS first.** Steady 60 fps comes first: effects scale down to keep it. Every effect gets its own switch, plus presets. Framecheck measures only the big ones (volumetrics, SSR, DLSS).

- Parallax (deep bumps) on walls and bricks, roads and pavements, floors inside, and bullet holes.
- Screen-space reflections on wet roads and puddles. Full volumetric fog with light beams. Motion blur as an option, off.
- Rain: drops on the camera, wet darker shinier surfaces, ripples in puddles, drips from edges.
- Lighting: ray-traced GI later, when Godot has it. The nearest few small lights cast shadows. Film look: vignette, lens flares, chromatic aberration (no grain).
- Guns: the flash lights up the room, smoke lingers, shell casings bounce and stay.
- Fire: volumetric, heat shimmer, embers and sparks, scorch marks. Depth of field only when aiming.
- People: subsurface skin, wet eyes, sweat and dirt, blood soaking into clothes. Cloth sway.
- Decals: footprints (bloody, muddy), tyre marks, drag marks, bullet holes per material.
- Grass and trees sway and bend. Moving volumetric clouds. SSAO + SSIL.
- Night: neon glow and bloom, flickering lamps, car headlights, lamps you can shoot out.
- Water: foam and wake behind the boat, underwater fog.
- Hurt: blur and red edges, colours drain near death, blood on the lens, double vision after a punch or blast.
- Textures stay as they are (memory). Destruction: dust, rubble stays, wood splinters, sparks on metal.
- Upscaling: add NVIDIA DLSS (RTX 5060). Look presets: Realistic (default), CCTV, Old film, Night vision.
- Weapons: wear and scratches, blood on guns too, scope glint, hands that get bloody and dirty.

### Where it stands (19 Dec 2026)

Sound (§14), done: Steam Audio walls and echoes, rebuilt when glass or walls break; echoes off buildings and ear
ringing; bullet crack and whizz; footsteps by floor and shoe; impacts by material; the town around you (birds, wind,
horns, thunder, muffled indoors); police radios, megaphone, doppler; mixer; cheap body cam mic; under water; breathing
and gear; shot radios; sound arrows; sounds inside buildings; people turn to screams, glass and alarms.
Left: voices through the wall simulation (too many sources for little gain).

Graphics (§15), done: DLSS (and Reflex); look presets; motion blur option; rain on the lens; rain rings in puddles;
double vision; casings that stay; sparks and splinters; embers and heat shimmer. Already there before: SSR, SSAO/SSIL,
SDFGI, volumetric fog and beams, lens flares, skin SSS, scorch marks, bloody hands and guns, shootable lamps.
Left: moving clouds, cloth sway, tyre and drag marks, boat wake and underwater fog, sweat and wet
eyes, scope glint, more small lights with shadows.

New answers (19 Dec, second round): 60 fps at 1080p; reflections drop first when it gets slow; friends' PCs are mixed; ask
before choosing graphics settings on the first start; up to 6 GB of graphics memory; photo-real; 2K textures; download up to
2 GB; **buildings and guns first**; a bit worn; real depth in walls; some graffiti; visible fabric; pores.
Done: houses of brick and block with real depth (look/wall.gdshader, tools/make_walls.py), lighter frames and ledges.
Done: the weapons in 2K (weapon/fine, tools/make_guns.py) with grain, scratches and worn edges; the colour pictures of 132
models were made linear twice and far too dark (tools/fix_dark_pictures.py: run it on every new model from the library).
Next: graphics settings suggested on the first start.

Also done (19 Dec): Discord status and call list, stream safe mode (F8), brightness; playing over the internet with a
join code (net/tunnel.gd: a Cloudflare quick tunnel and web sockets; friends need only the game). VERSION is 9.

Next after that: real animals, then the optimising pass and an .exe.

## 16. The road to 3.0: a MUCH bigger city (asked for on 20 December 2026)

1.0 alpha is out. The goal for 3.0 is a much bigger city. How big, and what is in it, is still open, apart from the wishes
for a bigger town in §10 and §11. Suggested order (not agreed yet):

1. A real online match between two homes. It has never been tested, and a bigger city sends more over the line.
2. Load the city in pieces: streets near you in full, far ones simple, insides only when near. The same for people,
   sounds and online play. Keep 60 fps at 1080p and at most 6 GB of graphics memory.
3. One new district as a test of that, measured, before building more.
4. The other districts, one at a time, each one playable when it is done.
5. Ways to get around that fit the size, and people, traffic and police spread over the whole city.

Also a goal for later, not now (20 December 2026): so photo-real that you cannot tell whether it is real, with really realistic
gore. Suggested: after the city loads in pieces, and tried on one street and one person first, before doing everything.
Squelchy gore sounds stay out.

## 17. Photoreal (50 answers, 20 December 2026)

Order: today's fixes, then the new street, then the gore. A build to play after each finished part; the friends' installer
only when asked.

- Light: worked out ahead (baked), one fixed time, bright midday, clear blue sky; clouds move slowly when it is cloudy. Indoors a
  bit brighter than real. Where a wall or window breaks: a soft live light comes in at the hole.
- Mostly dry, a few puddles. Reflections cheap and steady (probes and what is on screen).
- Picture: the human eye, clean, by default. It sets its own brightness only a little (own choice, not answered). DLSS Quality
  on RTX cards. Frame generation as an option, off; first check that it works.
- Faces blurred like in released body cam footage: soft, everybody, never slips; its own switch, off at first.
- New street, joined to the town at once: quiet, 6 modern houses (white walls, flat roofs, big windows), about 60 m, very
  good, all can be entered. Gardens with real 3D grass. Some clutter. Plants sway near you. About 6 people. The ground stays the mix
  it is. Windows of houses that cannot be entered: fake rooms with depth.
- Cars: better paint, glass, dirt and reflections near you.
- People: improve the ones there are (faces, hair, clothes, movement); loose clothes move near you.
- Gore, most wanted: blood, how bodies fall, what is inside. Wounds like real ones; every weapon very different; clothes tear and soak.
  Blood runs downhill, finer spray, spreads by touch. Falling like in real footage. The wounded crawl for help. Very detailed organs.
  No new squelchy sounds.
- Free add-ons and models with a fitting licence are fine (read the code first, credit them). Download up to 4 GB. Only good PCs need to run
  it. First loading may take a few minutes to avoid stutter. A more interesting loading screen.
- Too slow for 60 fps: resolution, grass and clutter go first (replaces "reflections first").
- When all of this is done: version 1.1 and a release trailer filmed in the game. Not with the copyrighted songs.

Done (20 December 2026): the picture no longer goes dark when the sun stands in a puddle (auto_exposure_max_sensitivity is how far it
may go down, min how far up; no sun reflections under clouds); shop windows no longer zigzag far away; far bricks calmer; the game
starts again by itself when the graphics card refuses Vulkan. Tried and dropped: hidden people in even bigger steps (saved nothing).

**Done so far (20 December 2026):** the new street (lane/): six modern houses you can walk into, gardens with grass, cars, and
houses and trees beyond the fences. Its light is worked out ahead in Blender: run tools/lane_test.tscn without a window, then
tools/bake_lane.py and tools/smooth_lane.py. After moving a wall or changing a house it has to be done again. The eye gets used
to dark rooms in every look now, and the town's houses have brick backs with windows.
Plants and grass make way for whoever walks through them, and there are shrubs and things lying about in the gardens.

## 18. Online, comfort and bugs (30 answers, 20 December 2026)

Order: first launch and settings, then the build, the gore that is left (17), and the rest of this list.

**First launch and settings** (done, 20 December 2026)
- An intro on the first launch: just the logo, 10 seconds: Grimtown carved in stone, blood runs over it.
- Then: an 18+ check, brightness, gore level, and graphics picked by itself by testing the PC.
- Settings screen: a search box, what each setting does in a small picture, how much fps it costs, rare ones under Advanced.
- Remember the last setup (map, weapon). Hints while playing, the first time something is possible.

**Online**
- 4 players. Join at any time. A list of open games in the menu: all games are in it. The game ends with a message when the host leaves.
- Host: kick, ban, change the rules during the game. Text chat; Discord for talking. Name tags above heads.
- Respawn stays the default. Ride in one car together. No trading of weapons.
- With lag, smooth movement matters most.
- An older version: one button in the game downloads the new one.
- A friend can help test from another home.

**Bugs**
- A key opens a bug report to type in. It goes to GitHub through a small web helper, so that no key is inside the game. Reports
  are public: the game log (without names and folders), PC parts and settings. No screenshot, no place. The game asks every time.
- After a crash it asks too.
- People get stuck; walking through things. No stutters.

## 19. Graphics packages (58 answers, 20 December 2026)

Order: **hair (TressFX) first**, then liquid, then the rest. The pixelated picture and the bug reporter are still open.
A package that does not work well: drop it and say so. Pictures before and after, with the fps, before one goes in. Free ones only.
No limit on the download. NVIDIA-only is fine, other cards get a simpler version. Own switches only for the heavy ones.

- Picture: the sharpest, never below 60 fps in a fight. Still upscaled. People, blood and far things looked blocky; jagged edges
  bother most. Upscaling in the settings as two choices: first the kind, then how sharp.
- Upscalers to add: FSR 3 (before XeSS), XeSS, NIS, SMAA, FXAA, TAA. For everybody later, not for the RTX 5060.
- Measured (tools/sharp_test, moving people at 1680x1050, RTX 5060): every mode takes the same time (the processor is the limit);
  DLAA is the cleanest, then DLSS Quality; FSR 2 breaks up into blocks. DLAA is now what High and Ultra give an RTX card up to 1920x1200.
- Hair: tools/grow_hair.py makes the strands for 29 heads, look/hair.gd puts them on the nearest 4. TressFX runs on Godot 4.8; four heads cost up to 1 ms (RTX 5060). Open: curly hair is a bit big, ponytails stringy up close.
- DLSS: Frame Generation up to 4x, off at first; Reflex on, with a switch; the AI model under Advanced; new versions with game updates.
- Sharpening slider, starts low. Resolution that drops in fights, and less detail at the screen's edges: both as switches, off.
- TressFX hair on the nearest 3 to 5 people; reacts to wind, moving and falling.
- Liquid: the SPH fluid add-on first. For blood, pipes and hydrants, puddles and rain. Hair and liquid may use whatever stays at 60 fps.
  - Tried 2026-12-22: the SPH add-on (asset 5116) looked like small balls, worked only in one fixed box, and cost about 16 ms at 40,000 drops: dropped. Our own liquid blood (it ran down bodies, about 0.3 ms): the difference was too small, dropped by the user. The blood stays as it is.
  - 2026-12-22: the user took out the breathing after running and the rattle of your gear (sounds/body): they stay out.
- Cloth package for the nearest few. NVIDIA Flow for smoke and fire: test it. Breaking: improve our own (walls, glass, furniture, cars).
- Look for packages for sky and clouds, trees and grass, ground for the big city. Bodies that stumble: build it ourselves.
- NVIDIA's own ray-traced Godot: never. Our own build of Godot only if it is worth it. Ray-traced reflections as an option once Godot can.
- Light worked out ahead for the whole town. Small touch shadows only near you. Natural colours. Simple stand-ins only very far away.
- Blood: flying blood differs per weapon; pools on smooth floors, soaks into rough ones; dries slowly and realistically.
- People: hair first; should look great from about 5 m.
