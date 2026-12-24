<p align="center">
  <img src="docs/banner.png" alt="Vehicle Lock by C7 Scripts. A free, standalone vehicle lock for FiveM" width="100%">
</p>

<p align="center">
  <a href="https://docs.c7scripts.co.uk/free/vehicle-lock">Documentation</a> ·
  <a href="../../releases/latest">Download</a> ·
  <a href="https://discord.gg/P2xavUdWcn">Discord</a> ·
  <a href="https://store.c7scripts.co.uk">More scripts</a>
</p>

https://github.com/user-attachments/assets/f2263f3c-e5ee-4143-81ea-ca113aa48da2

# Vehicle Lock

A free, standalone vehicle lock for FiveM. Lock your vehicle and it stays locked until you unlock it, remove the lock, leave the server, or the vehicle is gone.

No framework or database is needed.

## What it does

| Feature | What it does |
|---|---|
| Remembers your lock | The server keeps track of who owns each vehicle and whether it's locked. If another script changes the doors, Vehicle Lock puts them back. |
| Works from anywhere | Lock and unlock from any distance, like a phone app. Server owners can set a limit. |
| Lets you in | Press <kbd>F</kbd> at your own locked vehicle. It unlocks and you get in. |
| Locks by itself | Get out, walk away, and it locks. It waits while someone else is driving. |
| Shared keys | Give a friend a key so they can lock, unlock and get in with <kbd>F</kbd>. They can't remove your lock or give out more keys. |
| ox_target options | Add Lock and Remove Lock on the driver's door, Give Key and Take Key on players. Optional. |
| Lights, doors and key fob | The lights flash, your character presses a key fob, and open doors close when it locks. Each one can be turned off. |
| One vehicle or more | Each player can have one vehicle at a time. Server owners can allow more. |
| Survives crashes and restarts | If a player crashes, their lock waits 5 minutes for them. Restarting the script doesn't lose any locks. Restarting the whole server clears them. |
| Checked on the server | Players can't lock, unlock or claim a vehicle that isn't theirs. |

## Lock sounds

<img src="docs/lock-sounds.png" alt="The lock sound menu" width="300" align="right">

Type `/locksound` to pick how your vehicle sounds when it locks. There are 12 recorded sounds, or you can use the vehicle's own horn.

Everyone nearby hears it, and it comes from the vehicle. With the recorded sounds:

- It gets quieter and duller with distance.
- Walls muffle it.
- Garages and tunnels echo.

Server owners can add their own sounds, or turn them off.

<br clear="right">

## Install

You need OneSync turned on. [ox_target](https://github.com/overextended/ox_target) is optional.

1. Download `c7-scripts-vehicle-lock-v1.0.0.zip` from [Releases](../../releases/latest).
2. Unzip it and put `c7-scripts-vehicle-lock` in your resources folder. Don't rename it.
3. Add this to your `server.cfg`:

```
ensure c7-scripts-vehicle-lock
```

4. Restart your server.

Don't use vMenu's vehicle locking system with this script.

## Use

Press <kbd>U</kbd> in the driver's seat to make the vehicle yours and lock it. Press it again to unlock. Players can change the key in Settings > Key Bindings > FiveM.

| Command | What it does |
|---|---|
| `/setlock` | Makes the vehicle you're driving yours and locks it. Also switches from your old one |
| `/removelock` | Unlocks your vehicle and stops it being yours |
| `/givekey 12` | Gives player 12 a key. They need to be close to you |
| `/takekey 12` | Takes player 12's key back. Without a number, takes back every key |
| `/lockfix` | Checks your lock again |
| `/locksound` | Opens the lock sound menu. With a number, it picks that sound |
| `/lockdebug` | Shows details in F8, to help find a problem |

## Settings

Everything is in `shared/config.lua`, with a note beside each setting. You can change the key and the commands, make the key need a double tap, and set the lock sound menu to dark or light. The [config page](https://docs.c7scripts.co.uk/free/vehicle-lock/config) goes through them all.

## Help

Read the [documentation](https://docs.c7scripts.co.uk/free/vehicle-lock), or ask in our [Discord](https://discord.gg/P2xavUdWcn).

## License

Copyright (C) 2026 C7 Scripts. Vehicle Lock is free software under the [GNU General Public License v3.0](LICENSE), and comes with no warranty.

You can use it, change it and share it. If you share it, changed or not, keep the copyright notice, include the source code and use the same license.

The lock sounds are cut from Creative Commons 0 recordings on Freesound. Their links are in `html/sounds/LICENSE-sounds.txt`. The fonts, Space Grotesk and JetBrains Mono, have their own licenses in `html/fonts`.
