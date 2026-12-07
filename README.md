# Discord Rich Presence

A REFramework script and plugin for Monster Hunter Wilds that shows what you are doing on your Discord profile: the quest and its type, the monsters you are hunting, your Hunter Rank and weapon, and how many hunters are with you. the plugin talks to the Discord app on the same PC.

## Key features

- Top line: the quest type and name, such as `Investigation: Rey Dau and Uth Duna`, `Event quest: ...` or `Arena quest: ...`. Outside quests it shows what you are doing, such as `Talking to Gemma`, `In the tent`, `At the item box`, `Looking at the map`, `Checking the item pouch`, `Fishing` or `On a Seikret`, and otherwise where you are: `Exploring Windward Plains`, `At base camp, ...` or `In a village, ...`.
- Second line: the monsters the quest targets, each named once (`Hunting Rey Dau and Uth Duna`), your Hunter Rank, and quests cleared this session if you turn it on. When there is more than one, they take turns every 20 seconds.
- Buttons: your group size with your weapon (`Lobby 37/100, Great Sword`, `Party 2/4, Bow`, `Link Party 3/4, Lance` or `Solo hunt, Hammer`), then your Hunter ID and hunter name if you turn them on, Hunter ID first. The lobby ID joins the group button. Other people see the buttons on your profile; Discord does not show them to you, so the REFramework menu lists them.
- Time played since the game started.
- Optional, all off by default: lobby ID, Hunter ID, hunter name, quests cleared this session.
- Optional picture with your HR and weapon on hover, and your own link buttons when the group and Hunter ID buttons leave room.
- The REFramework menu shows whether Discord is connected and the exact text and buttons it shows.

## Requirements

- Monster Hunter Wilds (PC, Steam)
- [REFramework](https://github.com/praydog/REFramework) for Monster Hunter Wilds
- The Discord desktop app, running on the same PC. Discord in a browser can't be reached.
- Linux or Steam Deck: Proton-CachyOS or GE-Proton, with the launch option below.

## Installation

1. Install REFramework if you do not have it.
2. Copy `wilds_discord_presence.lua` into `reframework/autorun/` and `wilds_discord_presence.dll` into `reframework/plugins/` in your game folder. Extracting the zip into the game folder does both.
3. Start Discord, then the game. Open the REFramework menu (Insert by default) and find **Discord Rich Presence**.

Activity sharing must be on in Discord (User Settings > Activity Privacy).

To uninstall, delete both files. Your settings are in `reframework/data/wilds_discord_presence_config.json`.

### Linux and Steam Deck

The plugin looks for Discord on a Windows pipe. Under Proton that pipe only exists while Proton's Discord bridge runs, and the bridge stays off until you set `PROTON_DISCORD_BRIDGE=1`.

Right-click the game in Steam, then Properties, General, Launch Options, and put it first:

```
PROTON_DISCORD_BRIDGE=1 %command%
```

If you already have launch options, such as the `WINEDLLOVERRIDES` line for REFramework, keep them and add the variable in front:

```
PROTON_DISCORD_BRIDGE=1 WINEDLLOVERRIDES="dinput8=n,b" %command%
```

## Settings

- **Show on Discord**: off keeps only "Playing" and the play time.
- **Quest name**: off shows only the quest type.
- **Monsters you are hunting**
- **What you are doing**: talking to someone, the tent, the item box and other camp menus, the map, the start menu and item pouch, fishing. Off shows where you are instead.
- **Where you are**: the region, base camp or village. Off shows Exploring.
- **Hunter Rank**
- **Weapon**
- **Group size**
- **Quests cleared this session**
- **Lobby ID**: anyone who sees your profile can use it to find your lobby.
- **Hunter ID**
- **Hunter name**
- **Group size, lobby ID, Hunter ID, name and weapon on buttons**: on by default. Off puts them on the second line, taking turns, and the group size goes back after it, as (37 of 100).
- **Link these buttons open**: Discord needs a web link on every button. The game's Steam store page by default.

Under **Picture and buttons**:

- **Picture**: an https link to an image. Discord shows it next to your status, with your HR and weapon on hover.
- **Your own Discord app ID**: makes Discord show your app's name instead of this one, and lets you use picture keys from your app's Art Assets.
- **Button 1** and **Button 2**: a label of up to 32 characters and a web link. Discord shows two buttons at most, so these appear only when the group and Hunter ID buttons leave room. Other people see the buttons on your profile; Discord does not show them to you.

## Compatibility

The script only reads the game. It writes nothing to your save and works online and offline.

## Known issues

- Discord can take a few seconds to show a change. The script writes at most once every 3 seconds and the plugin checks every 2 seconds.
- An NPC whose name the game does not give is left out; the top line shows where you are instead.
- A quest type the script does not know shows as `Quest`.

## Troubleshooting

- **Menu missing**: check that `wilds_discord_presence.lua` sits in `reframework/autorun/` and that REFramework shows no script errors.
- **"the plugin has not started"**: `wilds_discord_presence.dll` is missing from `reframework/plugins/`.
- **"Discord: not reachable"**: Discord is closed, or on Linux the launch option is missing or the Proton version has no Discord bridge.
- **Discord shows only "Playing"**: turn on Activity Privacy sharing in Discord, and check **Show on Discord** in the menu.

## Credits

- [praydog](https://www.nexusmods.com/profile/praydog?gameId=6993), for REFramework.
- [lingsamuel](https://www.nexusmods.com/profile/lingsamuel?gameId=6993), for [_CatLib](https://www.nexusmods.com/monsterhunterwilds/mods/65), whose friend checker and text helpers showed how to read member counts, Hunter IDs and weapon names.
- [arucuu](https://www.nexusmods.com/profile/arucuu?gameId=6993) DPS Meter for reading Hunter Rank and hunter names
- [arucuu](https://www.nexusmods.com/profile/arucuu?gameId=6993) Lobby ID Display for the lobby ID detection
- [kmy0](https://www.nexusmods.com/profile/kmy0?gameId=6993) Quest Randomizer, for reading quest targets, monster names, quest titles and quest types.

## Support

If you'd like to support my work, you can buy me a coffee.

[![Buy me a coffee](https://img.shields.io/badge/Buy%20me%20a%20coffee-aph0nlc-FFDD00?logo=buymeacoffee&logoColor=black)](https://buymeacoffee.com/aph0nlc)
