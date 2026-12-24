local EVENT = 'c7-vehicle-lock:'
local SAVED = 'c7_vehiclelock_saved'
local RANGE_SLACK = 40.0
local FAR_AWAY = 50.0
local OUTSIDE_RANGE = 15.0
local NEAR_SLACK = 3.0
local PRESS_GAP_MS = 200
local SYNC_GAP_MS = 1000
local RELEASE_TRIES = 10
local GRACE_REASONS = { [4] = true, [5] = true, [6] = true, [12] = true }

local locks = {}
local releasing = {}
local lastDriver = {}
local lastPress = {}
local lastSync = {}
local sounds = {}
local claims = 0

local function dbg(...)
  if Config.Debug then print('^3[C7 Vehicle Lock]^7', ...) end
end

local function notify(src, kind, msg, ms)
  if src and src > 0 then TriggerClientEvent(EVENT .. 'notify', src, kind, msg, ms) end
end

local function registerWithCore()
  if GetResourceState('c7-core') ~= 'started' then return end
  pcall(function()
    exports['c7-core']:RegisterScript('vehiclelock', {
      label = 'Vehicle Lock',
      version = GetResourceMetadata(GetCurrentResourceName(), 'version', 0),
    })
  end)
end

local function licenseOf(src)
  return GetPlayerIdentifierByType(src, 'license') or ('source:' .. src)
end

local function save()
  local list = {}
  for _, rec in pairs(locks) do
    list[#list + 1] = {
      net = rec.net, ent = rec.ent, model = rec.model, owner = rec.owner,
      src = rec.src, locked = rec.locked, order = rec.order, leftAt = rec.leftAt, keys = rec.keys, sound = rec.sound,
    }
  end
  GlobalState:set(SAVED, list, false)
end

local function public(rec)
  local keys = {}
  for _, key in ipairs(rec.keys) do
    if key.src then keys[#keys + 1] = key.src end
  end
  return { net = rec.net, owner = rec.src or 0, locked = rec.locked, keys = keys, sound = rec.sound }
end

local function push(rec, by)
  save()
  TriggerClientEvent(EVENT .. 'update', -1, rec.net, public(rec), by or false)
end

local function canUse(rec, src)
  if rec.src == src then return true end
  for _, key in ipairs(rec.keys) do
    if key.src == src then return true end
  end
  return false
end

local function sameVehicle(rec)
  return DoesEntityExist(rec.ent) and GetEntityModel(rec.ent) == rec.model
end

local function forget(rec, unlock)
  if locks[rec.net] ~= rec then return end
  locks[rec.net] = nil
  if unlock and sameVehicle(rec) then
    releasing[rec.net] = { ent = rec.ent, model = rec.model, tries = 0 }
    for _, key in ipairs(rec.keys) do
      notify(key.src, 'info', 'The vehicle you had a key for no longer has a lock.', 3000)
    end
  end
  save()
  TriggerClientEvent(EVENT .. 'update', -1, rec.net, false, false)
  dbg('forgot', rec.net, unlock and 'and unlocked' or '')
end

local function vehicleFrom(net)
  if type(net) ~= 'number' or net ~= math.floor(net) or net < 1 or net > 65535 then return nil end
  local ent = NetworkGetEntityFromNetworkId(net)
  if not ent or ent == 0 or not DoesEntityExist(ent) or GetEntityType(ent) ~= 2 then return nil end
  return ent
end

local function recordFor(net)
  local rec = type(net) == 'number' and locks[net] or nil
  if rec and not sameVehicle(rec) then
    forget(rec, false)
    return nil
  end
  return rec
end

local function distanceTo(src, ent)
  local ped = GetPlayerPed(src)
  if not ped or ped == 0 then return nil end
  return #(GetEntityCoords(ped) - GetEntityCoords(ent))
end

local function inRange(src, ent)
  local distance = distanceTo(src, ent)
  if not distance then return false end
  return Config.KeyRange <= 0 or distance <= Config.KeyRange + RANGE_SLACK
end

local function howFar(src, ent)
  local distance = distanceTo(src, ent) or 0
  if distance < FAR_AWAY then return '' end
  if distance < 1000 then return (', %d m away'):format(math.floor(distance / 10 + 0.5) * 10) end
  return (', %.1f km away'):format(distance / 1000)
end

local function noteDrivers()
  for _, id in ipairs(GetPlayers()) do
    local src = tonumber(id)
    local ped = GetPlayerPed(src)
    local veh = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
    if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped then lastDriver[veh] = src end
  end
end

local function mayClaim(src, ent)
  local ped = GetPlayerPed(src)
  if not ped or ped == 0 then return false end
  local driver = GetPedInVehicleSeat(ent, -1)
  if driver == ped then return true end
  return driver == 0 and lastDriver[ent] == src
    and #(GetEntityCoords(ped) - GetEntityCoords(ent)) <= OUTSIDE_RANGE
end

local function ownedBy(src)
  local list = {}
  for _, rec in pairs(locks) do
    if rec.src == src then list[#list + 1] = rec end
  end
  table.sort(list, function(a, b) return a.order < b.order end)
  return list
end

local function usableBy(src)
  local list = {}
  for _, rec in pairs(locks) do
    if canUse(rec, src) then list[#list + 1] = rec end
  end
  return list
end

local function someoneElseClose(rec, src)
  local pos = GetEntityCoords(rec.ent)
  local function close(id)
    if not id or id == src then return false end
    local ped = GetPlayerPed(id)
    return ped and ped ~= 0 and #(GetEntityCoords(ped) - pos) <= Config.AutoLock.Distance + NEAR_SLACK
  end
  if close(rec.src) then return true end
  for _, key in ipairs(rec.keys) do
    if close(key.src) then return true end
  end
  return false
end

local function tooSoon(src)
  local now = GetGameTimer()
  if lastPress[src] and now - lastPress[src] < PRESS_GAP_MS then return true end
  lastPress[src] = now
  return false
end

local function sendAll(src)
  local list = {}
  for _, rec in pairs(locks) do list[#list + 1] = public(rec) end
  TriggerClientEvent(EVENT .. 'all', src, list)
end

local function validSound(id)
  if not Config.Sounds.PlayerChoice or type(id) ~= 'string' then return nil end
  for _, sound in ipairs(Config.Sounds.List) do
    if sound.id == id then return id end
  end
  return nil
end

local function setLocked(rec, locked, by)
  rec.locked = locked
  push(rec, by)
  dbg(locked and 'locked' or 'unlocked', rec.net, 'by', by)
  local far = howFar(by, rec.ent)
  notify(by, 'info', ('Vehicle %s%s.'):format(locked and 'locked' or 'unlocked', far), far == '' and 1800 or 3000)
end

RegisterNetEvent(EVENT .. 'ready', function(sound)
  local src = source
  local now = GetGameTimer()
  if lastSync[src] and now - lastSync[src] < SYNC_GAP_MS then return end
  lastSync[src] = now
  sounds[src] = validSound(sound)

  local license = licenseOf(src)
  for _, rec in pairs(locks) do
    if rec.owner == license and rec.src ~= src then
      rec.src = src
      rec.leftAt = nil
      push(rec)
      dbg('owner is back', rec.net, src)
    end
    for _, key in ipairs(rec.keys) do
      if key.license == license and key.src ~= src then
        key.src, key.last = src, src
        push(rec)
        dbg('key holder is back', rec.net, src)
      end
    end
  end
  sendAll(src)
end)

RegisterNetEvent(EVENT .. 'claim', function(net, switch)
  local src = source
  if tooSoon(src) then return end
  local ent = vehicleFrom(net)
  if not ent then return end

  if not mayClaim(src, ent) then
    return notify(src, 'error', 'Only the last person to drive this vehicle can add a lock to it.', 3000)
  end

  local rec = recordFor(net)
  if rec and rec.src ~= src then
    return notify(src, 'error', 'This vehicle already belongs to someone else.', 2500)
  end
  if rec then
    if rec.locked then
      push(rec)
      return notify(src, 'info', 'This is already your vehicle, and it is locked.', 2500)
    end
    return setLocked(rec, true, src)
  end

  local mine = ownedBy(src)
  if #mine >= Config.MaxVehicles then
    if switch ~= true then
      return notify(src, 'error', ('You already have a vehicle. Type /%s to switch to this one.'):format(Config.Commands.SetLock), 3500)
    end
    for i = 1, #mine - Config.MaxVehicles + 1 do forget(mine[i], true) end
  end

  claims = claims + 1
  releasing[net] = nil
  rec = {
    net = net, ent = ent, model = GetEntityModel(ent),
    owner = licenseOf(src), src = src, locked = true, order = claims, keys = {},
    sound = sounds[src] or Config.Sounds.Default,
  }
  locks[net] = rec
  push(rec, src)
  dbg('claimed', net, 'by', src)
  notify(src, 'success', 'This is now your vehicle, and it is locked.', 2500)
end)

RegisterNetEvent(EVENT .. 'setLock', function(net, locked)
  local src = source
  if type(locked) ~= 'boolean' or tooSoon(src) then return end
  local rec = recordFor(net)
  if not rec or not canUse(rec, src) then return end
  if not inRange(src, rec.ent) then
    return notify(src, 'error', 'Your vehicle is too far away.', 2200)
  end
  if rec.locked == locked then return push(rec) end
  setLocked(rec, locked, src)
end)

RegisterNetEvent(EVENT .. 'autoLock', function(net)
  local src = source
  if not Config.AutoLock.Enabled then return end
  local rec = recordFor(net)
  if not rec or not canUse(rec, src) or rec.locked then return end
  if GetPedInVehicleSeat(rec.ent, -1) ~= 0 or someoneElseClose(rec, src) then return end
  setLocked(rec, true, src)
end)

RegisterNetEvent(EVENT .. 'removeLock', function(net)
  local src = source
  local rec = recordFor(net)
  if not rec or rec.src ~= src then return end
  forget(rec, true)
  notify(src, 'success', 'Lock removed. The vehicle is unlocked and no longer yours.', 2500)
end)

RegisterNetEvent(EVENT .. 'fixLock', function()
  local src = source
  if tooSoon(src) then return end
  sendAll(src)
  local usable = usableBy(src)
  if #usable == 0 then return notify(src, 'info', "You don't have a vehicle set.", 2200) end
  for _, rec in ipairs(usable) do
    push(rec)
    notify(src, 'info', rec.locked and 'Lock checked. The vehicle is locked.' or 'Lock checked. The vehicle is unlocked.', 2200)
  end
end)

RegisterNetEvent(EVENT .. 'sound', function(id)
  local src = source
  local sound = validSound(id)
  if not sound or sounds[src] == sound or tooSoon(src) then return end
  sounds[src] = sound
  for _, rec in ipairs(ownedBy(src)) do
    rec.sound = sound
    push(rec)
  end
end)

RegisterNetEvent(EVENT .. 'giveKey', function(net, target)
  local src = source
  if not Config.SharedKeys.Enabled or tooSoon(src) then return end
  local rec = recordFor(net)
  if not rec or rec.src ~= src then return end
  if type(target) ~= 'number' or target < 1 or target ~= math.floor(target) or not GetPlayerName(target) then
    return notify(src, 'error', 'There is no player with that ID.', 2500)
  end
  if target == src then return notify(src, 'error', 'You already have a key. You own it.', 2500) end
  if canUse(rec, target) then return notify(src, 'error', 'They already have a key.', 2500) end

  local ped, other = GetPlayerPed(src), GetPlayerPed(target)
  if not ped or ped == 0 or not other or other == 0
    or #(GetEntityCoords(ped) - GetEntityCoords(other)) > Config.SharedKeys.GiveRange then
    return notify(src, 'error', 'They need to be close to you to take a key.', 2500)
  end

  local license, old = licenseOf(target), nil
  for _, key in ipairs(rec.keys) do
    if key.license == license then old = key end
  end
  if old then
    old.src, old.last = target, target
  elseif #rec.keys >= Config.SharedKeys.MaxPerVehicle then
    return notify(src, 'error', ('You have already shared all %d keys for this vehicle.'):format(Config.SharedKeys.MaxPerVehicle), 3000)
  else
    rec.keys[#rec.keys + 1] = { license = license, src = target, last = target }
  end
  push(rec)
  dbg('key given', rec.net, 'to', target)
  notify(src, 'success', ('You gave %s a key.'):format(GetPlayerName(target)), 2500)
  notify(target, 'success', ('%s gave you a key to their vehicle.'):format(GetPlayerName(src)), 3000)
end)

RegisterNetEvent(EVENT .. 'takeKey', function(target)
  local src = source
  if tooSoon(src) then return end
  local taken = 0
  for _, rec in ipairs(ownedBy(src)) do
    local before = #rec.keys
    for i = before, 1, -1 do
      local key = rec.keys[i]
      if target == nil or key.last == target then
        table.remove(rec.keys, i)
        notify(key.src, 'info', 'Your key to a vehicle was taken back.', 2500)
      end
    end
    if #rec.keys ~= before then
      taken = taken + before - #rec.keys
      push(rec)
    end
  end
  if taken == 0 then
    return notify(src, 'error', target == nil and "Nobody has a key to your vehicle." or "They don't have a key to your vehicle.", 2500)
  end
  notify(src, 'success', taken == 1 and 'Key taken back.' or ('%d keys taken back.'):format(taken), 2500)
end)

AddEventHandler('playerDropped', function(reason, _, code)
  local src = source
  lastPress[src], lastSync[src], sounds[src] = nil, nil, nil
  for ent, id in pairs(lastDriver) do
    if id == src then lastDriver[ent] = nil end
  end
  local text = tostring(reason or ''):lower()
  local crashed = GRACE_REASONS[code] or text:find('crash', 1, true) or text:find('timed out', 1, true)
  local keep = crashed and Config.CrashGraceMinutes > 0
  for _, rec in ipairs(ownedBy(src)) do
    if keep then
      rec.src = nil
      rec.leftAt = os.time()
      push(rec)
      dbg('owner lost connection, keeping', rec.net)
    else
      forget(rec, true)
    end
  end
  for _, rec in pairs(locks) do
    for i = #rec.keys, 1, -1 do
      if rec.keys[i].src == src then
        if keep then rec.keys[i].src = nil else table.remove(rec.keys, i) end
        push(rec)
      end
    end
  end
end)

AddEventHandler('entityRemoved', function(ent)
  lastDriver[ent] = nil
  for _, rec in pairs(locks) do
    if rec.ent == ent then
      forget(rec, false)
      break
    end
  end
  for net, item in pairs(releasing) do
    if item.ent == ent then releasing[net] = nil end
  end
end)

local function sweep()
  local now = os.time()
  local gone = {}
  for _, rec in pairs(locks) do
    if not sameVehicle(rec) then
      gone[#gone + 1] = { rec = rec, unlock = false }
    elseif not rec.src and now - (rec.leftAt or 0) >= Config.CrashGraceMinutes * 60 then
      gone[#gone + 1] = { rec = rec, unlock = true }
    end
  end
  for _, item in ipairs(gone) do forget(item.rec, item.unlock) end

  for net, item in pairs(releasing) do
    if not DoesEntityExist(item.ent) or GetEntityModel(item.ent) ~= item.model
      or GetVehicleDoorLockStatus(item.ent) <= 1 or item.tries >= RELEASE_TRIES then
      releasing[net] = nil
    elseif NetworkGetEntityOwner(item.ent) > 0 then
      item.tries = item.tries + 1
      SetVehicleDoorsLocked(item.ent, 1)
    end
  end
end

local function restore()
  local list = GlobalState[SAVED]
  if type(list) ~= 'table' then return end
  for _, rec in ipairs(list) do
    if sameVehicle(rec) then
      if rec.src and (not GetPlayerName(rec.src) or licenseOf(rec.src) ~= rec.owner) then
        rec.src = nil
        rec.leftAt = os.time()
      end
      rec.keys = rec.keys or {}
      for _, key in ipairs(rec.keys) do
        if key.src and (not GetPlayerName(key.src) or licenseOf(key.src) ~= key.license) then key.src = nil end
      end
      locks[rec.net] = rec
      claims = math.max(claims, rec.order)
    end
  end
  save()
end

restore()
CreateThread(registerWithCore)
AddEventHandler('c7core:ready', registerWithCore)

CreateThread(function()
  while true do
    Wait(2000)
    sweep()
  end
end)

CreateThread(function()
  while true do
    Wait(1000)
    noteDrivers()
  end
end)
