# Grimtown

A first-person Godot 4.8 game set in a busy town square and five other places. **Adults only (18+): extreme blood and gore.**

## Start it

In PowerShell, from this folder:

```powershell
godot --path .
```

The first time only, install Godot and let it import everything (this takes a few minutes):

```powershell
winget install GodotEngine.GodotEngine
godot_console --headless --path . --import
```

Open a new PowerShell window after installing, so that it finds `godot`.

You can also open the folder in the Godot 4.8 editor and press F5.

## Maps

**Play** shows the maps: the town square, the same town on a rainy night, an abandoned hospital, a subway station (stay off the tracks), a shopping mall and an old factory (the red barrels blow up). Whoever hosts a game with friends picks the map in the rules.

## Controls

| Key | |
|---|---|
| 1 / 2 / 3 | Pistol / taser / rocket launcher |
| 4 / 5 / 6 | Shotgun / rifle (hold to keep firing) / flamethrower |
| 7 / 8 / 9 / 0 | Knife / submachine gun / revolver / sniper rifle |
| Hold Q | The wheel with all sixteen, also the machine gun, grenade, bats, axe and chainsaw |
| X / V / B | On or off: silencer (pistol, submachine gun, rifle, sniper rifle) / red dot sight (rifle, submachine gun, shotgun) / laser |
| W A S D, Shift | Walk, run |
| C or Ctrl | Crouch |
| Space | Jump, or climb over what is in front of you (benches, counters, car bonnets, broken windows) |
| L | Torch |
| Q | A short press: put the weapon away, or take it out (so does the right mouse button, or the key of another weapon). Nobody is scared of empty hands, until you click: then you punch |
| R | Reload |
| Right click | Aim down the sights; throws the knife. With the sniper rifle, Shift holds your breath |
| E | Talk to somebody, or use what you look at: lights, TVs, radios, taps, cookers. Twice on the locked door of a flat kicks it in (or shoot the lock) |
| F | Drag a body along. **E** at a bin or cupboard hides it |
| Esc | Pause, clean up the blood, settings |
| F1 | Show or hide the list of keys |
| T / H / G | With friends: chat / hands up / dance |

## The people

They sit, shop, phone, chat and walk along with friends. A weapon in your hands scares them: they run, hide, or beg. Lower it or walk away, and somebody who begs runs for it. Somebody who hides cannot help whispering and peeking. Bump into them often enough and they push back. Their voices and the subtitles are in the settings.

## The police, and you

Too hard? Settings > "You cannot die" (only when playing alone).

When somebody gets through on the phone, the screen says so, and the police come: two in a car, and two more if it goes on. Put the weapon away when they tell you to, and they let you go if nobody saw you shoot. Otherwise hide for 40 seconds, or win. When it is calm again an ambulance takes the bodies away. The police can be switched off in the settings, or in the rules of a game with friends.

You can be hurt: red edges, a pounding heart and fading colours. Nobody hits you for a few seconds, and it heals. When you die there is a fresh town.

## Streets

Behind the square there are side streets, an alley, a car park and a gas station. Cars have alarms, glass, tires and doors that come off; the pumps blow up. Rockets break the walls inside buildings open and throw over lamps, benches and bins.

## Play with friends

Up to 4 players on the same Wi-Fi or network. Everybody needs the same version of the game.

1. Everybody: **Play with friends**, type a name, pick a character and clothes.
2. One person: **Host a game**, set the rules, **Open the lobby**. If Windows asks, allow Godot on private networks.
3. The others: **Find a game** and click it in the list. If it is not there, type the address that the host sees in the lobby.
4. The host presses **Start**. Nobody can join after that, and the game ends when the host leaves.

It uses UDP ports 47624 and 47625.

Showers pass over the town now and then and wash the blood away; when it has been quiet for a while, cleaners come with mops. Special kills run in slow motion (not with friends).

Gore, slow motion, limbs, screams and volume can be changed or turned off in the settings.

See [CREDITS.md](CREDITS.md) for the people, models and sounds used.
