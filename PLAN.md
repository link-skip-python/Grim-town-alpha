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
