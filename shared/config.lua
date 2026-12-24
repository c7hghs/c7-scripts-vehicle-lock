--[[
     ██████╗███████╗
    ██╔════╝╚════██║     C7 Scripts
    ██║         ██╔╝     Vehicle Lock                       v1.0.0
    ██║        ██╔╝      Settings file (config.lua)
    ╚██████╗   ██║
     ╚═════╝   ╚═╝       Docs      docs.c7scripts.co.uk/free/vehicle-lock/config
                         Support   discord.gg/P2xavUdWcn
                         Store     store.c7scripts.co.uk

    ────────────────────────────────────────────────────────────────

    How to use this file
      1. Find the setting you want to change. The note beside it says
         what it does and what you can set it to.
      2. Change only the value after the = sign.
         Keep 'quotes' around words, and the commas inside { }.
      3. Save the file, then restart the script in your server console:
           ensure c7-scripts-vehicle-lock
         Locked vehicles stay remembered when you do this.

    In this file
      1  General ............ debug lines, messages, dark or light
      2  Commands and keys .. the lock key and the chat commands
      3  Locking ............ range, how many vehicles, F to unlock, crashes
      4  Auto-lock .......... locking by itself when you walk away
      5  Lights and sounds .. key fob, flashing lights, doors, sounds
      6  ox_target .......... Add Lock and Remove Lock on the driver's door
      7  Shared keys ........ letting friends use your vehicle
]]

Config = {}


-- ════════════════════════════════════════════════════════════════
--  1  General
--     Debug lines, messages, and how the menu looks.
-- ════════════════════════════════════════════════════════════════

Config.Debug         = false   -- Extra lines in the server console and F8 to find problems. Off on a live server
Config.Notifications = true    -- Messages like "Vehicle locked". Uses C7 Core if you have it. true or false
Config.Theme         = 'dark'  -- How the lock sound menu looks. 'dark' or 'light'


-- ════════════════════════════════════════════════════════════════
--  2  Commands and keys
--     Type commands without the /. Players can change the key in
--     Settings > Key Bindings > FiveM.
-- ════════════════════════════════════════════════════════════════

Config.Key         = 'U'     -- Default key to lock and unlock. In the driver's seat it also sets your vehicle
Config.DoubleTap   = false   -- true: the key must be pressed twice quickly. Use this if you set the key to 'E'
Config.DoubleTapMs = 250     -- How quickly, in milliseconds. Only used with DoubleTap

Config.Commands = {
  SetLock    = 'setlock',      -- Sets the vehicle you're driving as yours and locks it. Also switches from your old one
  RemoveLock = 'removelock',   -- Unlocks your vehicle and stops it being yours
  FixLock    = 'lockfix',      -- Checks your lock again. It never changes locked to unlocked, or the other way round
  GiveKey    = 'givekey',      -- Gives a nearby player a key: /givekey 12
  TakeKey    = 'takekey',      -- Takes a key back: /takekey 12. Without a number it takes back every key
  Sound      = 'locksound',    -- Opens the lock sound menu. /locksound 2 picks number 2 without it
  Debug      = 'lockdebug',    -- Turns debug lines on or off, only for the player who types it
}


-- ════════════════════════════════════════════════════════════════
--  3  Locking
--     A lock is remembered until the player removes it, leaves the
--     server, or the vehicle is gone.
-- ════════════════════════════════════════════════════════════════

Config.KeyRange          = 0      -- How far away the lock key works, in metres. 0 means anywhere, like a phone app. 25.0 is like a real key fob
Config.MaxVehicles       = 1      -- How many vehicles one player can have at once. 1 or more
Config.UnlockOnEnter     = true   -- Pressing F at your own locked vehicle unlocks it and gets you in. true or false
Config.CrashGraceMinutes = 5      -- How long a lock waits for a player who crashed or timed out, in minutes. 0 to turn off


-- ════════════════════════════════════════════════════════════════
--  4  Auto-lock
--     Locks your vehicle when you get out and walk away. It waits while
--     someone else is driving, and leaves a vehicle you unlocked yourself.
-- ════════════════════════════════════════════════════════════════

Config.AutoLock = {
  Enabled  = true,   -- On or off. true or false
  Distance = 3.0,    -- How far you walk before it locks, in metres from the bodywork
  DelayMs  = 1000,   -- How long you must be that far away, in milliseconds. 1000 is one second
}


-- ════════════════════════════════════════════════════════════════
--  5  Lights and sounds
--     What happens when a vehicle locks or unlocks.
-- ════════════════════════════════════════════════════════════════

Config.Effects = {
  KeyFob     = true,   -- The player presses a key fob. true or false
  Lights     = true,   -- Hazards and headlights flash twice. true or false
  CloseDoors = true,   -- Open doors close when the vehicle locks. true or false
}

-- Sounds come from the vehicle. Everyone nearby hears them, quieter the further away they are
-- Distance, echo in garages and tunnels, and muffling behind walls all happen by themselves
Config.Sounds = {
  Enabled      = true,        -- On or off. true or false
  Volume       = 0.2,         -- How loud it is right beside the vehicle. 0.0 to 1.0
  Range        = 40.0,        -- How far away it can be heard, in metres
  SoundDelayMs = 300,         -- Wait before the sound plays, in milliseconds
  PlayerChoice = true,        -- Players can pick their own with /locksound. true or false
  Default      = 'chirp',     -- The id of the sound players start with, from the list below

  -- id: a short name with no spaces. name: what players see. lock and unlock: sound files inside the html folder
  -- horn = true uses the vehicle's own horn instead of sound files: one beep to lock, two to unlock
  List = {
    { id = 'chirp',      name = 'Fob chirp',           lock = 'sounds/chirp_lock.ogg',      unlock = 'sounds/chirp_unlock.ogg' },
    { id = 'quickchirp', name = 'Quick chirp',         lock = 'sounds/quickchirp_lock.ogg', unlock = 'sounds/quickchirp_unlock.ogg' },
    { id = 'lowbeep',    name = 'Low beep',            lock = 'sounds/lowbeep_lock.ogg',    unlock = 'sounds/lowbeep_unlock.ogg' },
    { id = 'alarm',      name = 'Alarm beep',          lock = 'sounds/alarm_lock.ogg',      unlock = 'sounds/alarm_unlock.ogg' },
    { id = 'toot',       name = 'Horn toot',           lock = 'sounds/toot_lock.ogg',       unlock = 'sounds/toot_unlock.ogg' },
    { id = 'vantoot',    name = 'Van clunk and toot',  lock = 'sounds/vantoot_lock.ogg',    unlock = 'sounds/vantoot_unlock.ogg' },
    { id = 'van',        name = 'Van clunk',           lock = 'sounds/van_lock.ogg',        unlock = 'sounds/van_unlock.ogg' },
    { id = 'suv',        name = 'SUV clunk',           lock = 'sounds/suv_lock.ogg',        unlock = 'sounds/suv_unlock.ogg' },
    { id = 'doors',      name = 'Car doors',           lock = 'sounds/doors_lock.ogg',      unlock = 'sounds/doors_unlock.ogg' },
    { id = 'heavy',      name = 'Heavy doors',         lock = 'sounds/heavy_lock.ogg',      unlock = 'sounds/heavy_unlock.ogg' },
    { id = 'clunkbeep',  name = 'Clunk and beep',      lock = 'sounds/clunkbeep_lock.ogg',  unlock = 'sounds/clunkbeep_unlock.ogg' },
    { id = 'click',      name = 'Quiet click',         lock = 'sounds/click_lock.ogg',      unlock = 'sounds/click_unlock.ogg' },
    { id = 'horn',       name = 'Vehicle horn',        horn = true },
  },
}


-- ════════════════════════════════════════════════════════════════
--  6  ox_target
--     Options on the driver's door, and on players for shared keys.
--     Does nothing without ox_target.
--     Only the last person to drive a vehicle can add a lock to it.
-- ════════════════════════════════════════════════════════════════

Config.Target = {
  Enabled     = true,            -- On or off. true or false. The commands and the key work either way
  Distance    = 2.0,             -- How close a player must be, in metres
  AddLabel    = 'Add Lock',      -- Text on the option that sets the vehicle as yours and locks it
  RemoveLabel = 'Remove Lock',   -- Text on the option that unlocks it and stops it being yours
  GiveLabel   = 'Give Key',      -- Text on the option that gives a player a key to your vehicle
  TakeLabel   = 'Take Key',      -- Text on the option that takes their key back
}


-- ════════════════════════════════════════════════════════════════
--  7  Shared keys
--     A key lets a friend lock, unlock and get in. They can't remove
--     your lock or give out keys. Keys end when the lock does.
-- ════════════════════════════════════════════════════════════════

Config.SharedKeys = {
  Enabled       = true,   -- On or off. true or false
  MaxPerVehicle = 3,      -- How many players can have a key to one vehicle
  GiveRange     = 5.0,    -- How close the other player must be when you give a key, in metres
}
