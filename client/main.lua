local EVENT = 'c7-vehicle-lock:'
local ENTER_CONTROL = 23
local ENTER_RANGE = 4.0
local WATCH_RANGE = 10.0
local NEAR_RANGE = 25.0
local ENTER_HOLD_MS = 8000
local FULL_VOLUME_RANGE = 3.0
local ECHO = 0.5
local SOUND_KEY = 'sound'

local locks = {}
local mine = {}
local usable = {}
local armed = {}
local flashing = {}
local drove = {}
local entering = nil
local lastPress = 0
local debugOn = Config.Debug == true

local function dbg(...)
  if debugOn then print('^3[C7 Vehicle Lock]^7', ...) end
end

local function yes(value)
  return value == true or value == 1
end

local function notify(kind, msg, ms)
  dbg(kind, msg)
  if not Config.Notifications then return end
  if GetResourceState('c7-core') == 'started' and pcall(function() exports['c7-core']:Notify(kind, msg, ms or 2500) end) then return end
  BeginTextCommandThefeedPost('STRING')
  AddTextComponentSubstringPlayerName(msg)
  EndTextCommandThefeedPostTicker(false, false)
end

local function vehicleFor(net)
  if not NetworkDoesNetworkIdExist(net) or not NetworkDoesEntityExistWithNetworkId(net) then return nil end
  local veh = NetworkGetEntityFromNetworkId(net)
  if veh == 0 or not DoesEntityExist(veh) or not IsEntityAVehicle(veh) then return nil end
  return veh
end

local function netFor(veh)
  if veh == 0 or not NetworkGetEntityIsNetworked(veh) then return 0 end
  return NetworkGetNetworkIdFromEntity(veh)
end

local function gapTo(veh)
  local low, high = GetModelDimensions(GetEntityModel(veh))
  local pos = GetEntityCoords(PlayerPedId())
  local at = GetOffsetFromEntityGivenWorldCoords(veh, pos.x, pos.y, pos.z)
  local x = math.max(low.x - at.x, 0.0, at.x - high.x)
  local y = math.max(low.y - at.y, 0.0, at.y - high.y)
  local z = math.max(low.z - at.z, 0.0, at.z - high.z)
  return math.sqrt(x * x + y * y + z * z)
end

local function nearestUsable(range, lockedOnly)
  local bestNet, bestVeh, bestGap
  for net in pairs(usable) do
    if not lockedOnly or locks[net].locked then
      local veh = vehicleFor(net)
      local gap = veh and gapTo(veh)
      if gap and gap <= range and (not bestGap or gap < bestGap) then
        bestNet, bestVeh, bestGap = net, veh, gap
      end
    end
  end
  return bestNet, bestVeh
end

local function keyRange()
  return Config.KeyRange > 0 and Config.KeyRange or math.huge
end

local function farUsable()
  local net = nearestUsable(keyRange())
  if net then return net end
  local shared
  for id in pairs(usable) do
    if not vehicleFor(id) then
      if mine[id] then return id end
      shared = shared or id
    end
  end
  return shared
end

local function nearestVehicle(range)
  local best, bestGap
  for _, veh in ipairs(GetGamePool('CVehicle')) do
    local gap = gapTo(veh)
    if gap <= range and (not bestGap or gap < bestGap) then best, bestGap = veh, gap end
  end
  return best
end

local function apply(veh, locked)
  local status = GetVehicleDoorLockStatus(veh)
  if locked and status ~= 2 then
    SetVehicleDoorsLocked(veh, 2)
  elseif not locked and status > 1 then
    SetVehicleDoorsLocked(veh, 1)
  end
  if yes(GetVehicleDoorsLockedForPlayer(veh, PlayerId())) then
    SetVehicleDoorsLockedForAllPlayers(veh, false)
  end
end

local function applyAll()
  for net, lock in pairs(locks) do
    local veh = vehicleFor(net)
    if veh then apply(veh, lock.locked) end
  end
end

local function store(net, lock)
  local me = GetPlayerServerId(PlayerId())
  locks[net] = lock or nil
  mine[net] = lock and lock.owner == me or nil
  usable[net] = mine[net]
  for _, id in ipairs(lock and lock.keys or {}) do
    if id == me then usable[net] = true end
  end
  if not usable[net] or lock.locked then armed[net] = nil end
end

local function flash(veh)
  if not Config.Effects.Lights or flashing[veh] then return end
  flashing[veh] = true
  CreateThread(function()
    local before = GetVehicleIndicatorLights(veh)
    for _ = 1, 2 do
      if not DoesEntityExist(veh) then break end
      SetVehicleIndicatorLights(veh, 0, true)
      SetVehicleIndicatorLights(veh, 1, true)
      SetVehicleLights(veh, 2)
      Wait(160)
      if not DoesEntityExist(veh) then break end
      SetVehicleIndicatorLights(veh, 0, false)
      SetVehicleIndicatorLights(veh, 1, false)
      SetVehicleLights(veh, 0)
      Wait(160)
    end
    if DoesEntityExist(veh) then
      SetVehicleIndicatorLights(veh, 1, before == 1 or before == 3)
      SetVehicleIndicatorLights(veh, 0, before == 2 or before == 3)
    end
    flashing[veh] = nil
  end)
end

local function pressFob()
  local ped = PlayerPedId()
  if not Config.Effects.KeyFob or IsEntityDead(ped) or IsPedRagdoll(ped) or IsPedInAnyVehicle(ped, true) then return end
  CreateThread(function()
    local dict = 'anim@mp_player_intmenu@key_fob@'
    RequestAnimDict(dict)
    local stop = GetGameTimer() + 2000
    while not HasAnimDictLoaded(dict) do
      if GetGameTimer() > stop then return end
      Wait(0)
    end
    TaskPlayAnim(ped, dict, 'fob_click', 8.0, -8.0, 700, 48, 0.0, false, false, false)
    RemoveAnimDict(dict)
  end)
end

local function soundFor(id)
  for i, sound in ipairs(Config.Sounds.List) do
    if sound.id == id then return sound, i end
  end
  if id ~= Config.Sounds.Default then return soundFor(Config.Sounds.Default) end
  return Config.Sounds.List[1], 1
end

local function blocked(from, to, veh)
  local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1, veh, 7)
  local _, hit = GetShapeTestResult(ray)
  return hit == true or hit == 1
end

local function surroundings(veh)
  local at = GetEntityCoords(veh) + vector3(0.0, 0.0, 1.0)
  local walls = 0
  for i = 0, 7 do
    local angle = math.rad(i * 45)
    if blocked(at, at + vector3(math.cos(angle) * 25.0, math.sin(angle) * 25.0, 0.0), veh) then walls = walls + 1 end
  end
  local indoor = GetInteriorFromEntity(veh) ~= 0
    or (walls >= 3 and blocked(at, at + vector3(0.0, 0.0, 12.0), veh))
  return indoor, walls / 8
end

local function hearing(veh)
  local ped = PlayerPedId()
  local inside = GetVehiclePedIsIn(ped, false)
  if inside == veh then return { volume = 1.0, echo = 0.0, pan = 0.0, cutoff = 6000 } end
  local from = GetGameplayCamCoord()
  local at = GetEntityCoords(veh)
  local distance = #(at - GetEntityCoords(ped))
  if distance >= Config.Sounds.Range then return nil end

  local far = math.max(0.0, (distance - FULL_VOLUME_RANGE) / math.max(1.0, Config.Sounds.Range - FULL_VOLUME_RANGE))
  local x, y = at.x - from.x, at.y - from.y
  local flat = math.max(0.1, math.sqrt(x * x + y * y))
  local heading = math.rad(GetGameplayCamRot(2).z)
  local side = (x * math.cos(heading) + y * math.sin(heading)) / flat
  local indoor, walls = surroundings(veh)
  local volume, cutoff = (1.0 - far) ^ 2, 18000 - 13000 * far
  local away = math.min(1.0, math.max(0.0, (distance - 5.0) / 10.0))
  local echo = (1.0 - far) * (indoor and 1.4 or (0.2 + far) * away * (0.4 + 0.6 * walls))
  if inside ~= 0 then cutoff = math.min(cutoff, 2500) end
  if not HasEntityClearLosToEntity(ped, veh, 17) then
    cutoff, volume = math.min(cutoff, 1600), volume * 0.7
  end
  return { volume = volume, echo = echo * ECHO, indoor = indoor, pan = side * 0.8, cutoff = math.floor(cutoff) }
end

local function beepHorn(veh, times)
  for i = 1, times do
    if not DoesEntityExist(veh) then return end
    StartVehicleHorn(veh, 120, joaat('HELDDOWN'), false)
    if i < times then Wait(260) end
  end
end

local function playFrom(veh, locked, id)
  if not Config.Sounds.Enabled then return end
  local sound = soundFor(id)
  SetTimeout(Config.Sounds.SoundDelayMs, function()
    if not DoesEntityExist(veh) then return end
    local heard = hearing(veh)
    if not heard then return end
    if sound.horn then return beepHorn(veh, locked and 1 or 2) end
    SendNUIMessage({
      action = 'playSound', src = locked and sound.lock or sound.unlock,
      volume = Config.Sounds.Volume * heard.volume, echo = Config.Sounds.Volume * heard.echo,
      indoor = heard.indoor, pan = heard.pan, cutoff = heard.cutoff,
    })
  end)
end

local function mySound()
  return Config.Sounds.PlayerChoice and GetResourceKvpString(SOUND_KEY) or nil
end

local function getIn(net, veh)
  local seat
  if IsVehicleSeatFree(veh, -1) then
    seat = -1
  else
    for i = 0, GetVehicleMaxNumberOfPassengers(veh) - 1 do
      if IsVehicleSeatFree(veh, i) then seat = i break end
    end
  end
  armed[net] = { hold = GetGameTimer() + ENTER_HOLD_MS }
  if seat then TaskEnterVehicle(PlayerPedId(), veh, 10000, seat, 2.0, 1, 0) end
end

local function setLock(net, locked)
  TriggerServerEvent(EVENT .. 'setLock', net, locked)
end

local function press()
  if IsPauseMenuActive() or IsEntityDead(PlayerPedId()) then return end

  local ped = PlayerPedId()
  local veh = GetVehiclePedIsIn(ped, false)
  local net = netFor(veh)
  if usable[net] then return setLock(net, not locks[net].locked) end

  local driving = veh ~= 0 and net ~= 0 and GetPedInVehicleSeat(veh, -1) == ped
  if driving and not locks[net] and not next(mine) then
    return TriggerServerEvent(EVENT .. 'claim', net, false)
  end

  local near = nearestUsable(math.min(NEAR_RANGE, keyRange()))
  if near then return setLock(near, not locks[near].locked) end
  if driving and not locks[net] then return TriggerServerEvent(EVENT .. 'claim', net, false) end

  local far = farUsable()
  if far then return setLock(far, not locks[far].locked) end

  if locks[net] then return notify('error', 'This vehicle already belongs to someone else.') end
  if next(usable) then return notify('error', 'Your vehicle is too far away.') end
  notify('info', "Sit in the driver's seat and press the lock key to set your vehicle.")
end

local function myVehicle()
  local net = netFor(GetVehiclePedIsIn(PlayerPedId(), false))
  if mine[net] then return net end
  local best, bestGap
  for id in pairs(mine) do
    local veh = vehicleFor(id)
    local gap = veh and gapTo(veh) or math.huge
    if not bestGap or gap < bestGap then best, bestGap = id, gap end
  end
  return best
end

local function hasKey(net, id)
  for _, holder in ipairs(locks[net].keys) do
    if holder == id then return true end
  end
  return false
end

local function serverIdOf(ped)
  local player = NetworkGetPlayerIndexFromPed(ped)
  return player ~= -1 and GetPlayerServerId(player) or 0
end

local function noteDriving()
  local ped = PlayerPedId()
  local veh = GetVehiclePedIsIn(ped, false)
  if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then return end
  local net = netFor(veh)
  if net ~= 0 then drove[net] = GetEntityModel(veh) end
end

VehicleLock = {}

function VehicleLock.canAdd(veh)
  local net = netFor(veh)
  return net ~= 0 and not locks[net] and drove[net] == GetEntityModel(veh) and IsVehicleSeatFree(veh, -1)
end

function VehicleLock.canRemove(veh)
  return mine[netFor(veh)] == true
end

function VehicleLock.add(veh)
  local net = netFor(veh)
  if net ~= 0 then TriggerServerEvent(EVENT .. 'claim', net, true) end
end

function VehicleLock.remove(veh)
  local net = netFor(veh)
  if mine[net] then TriggerServerEvent(EVENT .. 'removeLock', net) end
end

function VehicleLock.canGive(ped)
  local net, id = myVehicle(), serverIdOf(ped)
  return net ~= nil and id > 0 and not hasKey(net, id)
end

function VehicleLock.canTake(ped)
  local id = serverIdOf(ped)
  for net in pairs(mine) do
    if id > 0 and hasKey(net, id) then return true end
  end
  return false
end

function VehicleLock.give(id)
  local net = myVehicle()
  if not net then return notify('error', "You don't have a vehicle set.") end
  TriggerServerEvent(EVENT .. 'giveKey', net, id)
end

function VehicleLock.take(id)
  if not next(mine) then return notify('error', "You don't have a vehicle set.") end
  TriggerServerEvent(EVENT .. 'takeKey', id)
end

function VehicleLock.giveTo(ped)
  VehicleLock.give(serverIdOf(ped))
end

function VehicleLock.takeFrom(ped)
  VehicleLock.take(serverIdOf(ped))
end

VehicleLock.notify = notify
VehicleLock.beep = beepHorn

function VehicleLock.soundId()
  return soundFor(mySound() or Config.Sounds.Default).id
end

function VehicleLock.pickSound(id)
  if soundFor(id).id ~= id then return end
  SetResourceKvp(SOUND_KEY, id)
  TriggerServerEvent(EVENT .. 'sound', id)
end

function VehicleLock.hornVehicle()
  local net = myVehicle()
  local veh = net and vehicleFor(net)
  if veh and gapTo(veh) <= NEAR_RANGE then return veh end
  local ped = PlayerPedId()
  local inside = GetVehiclePedIsIn(ped, false)
  if inside ~= 0 and GetPedInVehicleSeat(inside, -1) == ped then return inside end
  return nil
end

RegisterNetEvent(EVENT .. 'notify', notify)

RegisterNetEvent(EVENT .. 'all', function(list)
  local seen = {}
  for _, lock in ipairs(list) do
    seen[lock.net] = true
    store(lock.net, lock)
  end
  for net in pairs(locks) do
    if not seen[net] then store(net, false) end
  end
  applyAll()
end)

RegisterNetEvent(EVENT .. 'update', function(net, lock, by)
  local had = locks[net] ~= nil
  store(net, lock)
  dbg('update', net, lock and (lock.locked and 'locked' or 'unlocked') or 'removed')

  local veh = vehicleFor(net)
  if not lock then
    if had and veh then apply(veh, false) end
    return
  end
  if veh then apply(veh, lock.locked) end

  local walkingIn = entering and entering.net == net and GetGameTimer() < entering.stop and not lock.locked
  if walkingIn then
    entering = nil
    if veh then getIn(net, veh) end
  end

  if not by then return end
  if veh then
    flash(veh)
    playFrom(veh, lock.locked, lock.sound)
    if lock.locked and Config.Effects.CloseDoors then SetVehicleDoorsShut(veh, false) end
  end
  if by == GetPlayerServerId(PlayerId()) then
    if not walkingIn then pressFob() end
  end
end)

RegisterCommand('c7_vehiclelock_key', function()
  local now = GetGameTimer()
  if Config.DoubleTap and now - lastPress > Config.DoubleTapMs then
    lastPress = now
    return
  end
  lastPress = 0
  press()
end, false)
RegisterKeyMapping('c7_vehiclelock_key', 'Lock or unlock your vehicle', 'keyboard', Config.Key)

RegisterCommand(Config.Commands.SetLock, function()
  local ped = PlayerPedId()
  local veh = GetVehiclePedIsIn(ped, false)
  if veh == 0 or GetPedInVehicleSeat(veh, -1) ~= ped then
    return notify('error', "Sit in the driver's seat to set this as your vehicle.")
  end
  if not NetworkGetEntityIsNetworked(veh) then
    NetworkRegisterEntityAsNetworked(veh)
    local stop = GetGameTimer() + 2000
    while not NetworkGetEntityIsNetworked(veh) and GetGameTimer() < stop do Wait(50) end
  end
  local net = netFor(veh)
  if net == 0 then return notify('error', "This vehicle can't be locked.") end
  TriggerServerEvent(EVENT .. 'claim', net, true)
end, false)

RegisterCommand(Config.Commands.RemoveLock, function()
  local net = netFor(GetVehiclePedIsIn(PlayerPedId(), false))
  if not mine[net] then net = myVehicle() end
  if not net then return notify('error', "You don't have a vehicle set.") end
  TriggerServerEvent(EVENT .. 'removeLock', net)
end, false)

if Config.SharedKeys.Enabled then
  RegisterCommand(Config.Commands.GiveKey, function(_, args)
    local id = math.tointeger(tonumber(args[1]))
    if not id then return notify('error', ("Type the player's ID, for example /%s 12."):format(Config.Commands.GiveKey)) end
    VehicleLock.give(id)
  end, false)

  RegisterCommand(Config.Commands.TakeKey, function(_, args)
    local id = math.tointeger(tonumber(args[1]))
    if args[1] and not id then
      return notify('error', ("Type the player's ID, for example /%s 12."):format(Config.Commands.TakeKey))
    end
    VehicleLock.take(id)
  end, false)
end

RegisterCommand(Config.Commands.FixLock, function()
  TriggerServerEvent(EVENT .. 'fixLock')
end, false)

RegisterCommand(Config.Commands.Debug, function()
  debugOn = not debugOn
  notify('info', debugOn and 'Vehicle Lock debug on. Details are in F8.' or 'Vehicle Lock debug off.')
  for net in pairs(usable) do
    local veh = vehicleFor(net)
    dbg(mine[net] and 'yours' or 'shared', net, 'record', locks[net].locked, 'doors', veh and GetVehicleDoorLockStatus(veh) or 'not loaded',
      'gap', veh and gapTo(veh) or '-', 'auto-lock waiting', armed[net] ~= nil)
  end
end, false)

CreateThread(function()
  while not NetworkIsSessionStarted() do Wait(250) end
  TriggerServerEvent(EVENT .. 'ready', mySound())
end)

CreateThread(function()
  while true do
    Wait(500)
    applyAll()
    noteDriving()
  end
end)

CreateThread(function()
  while Config.UnlockOnEnter do
    local wait = 500
    local ped = PlayerPedId()
    if next(usable) and GetVehiclePedIsIn(ped, false) == 0 and not IsEntityDead(ped) then
      local net, veh = nearestUsable(WATCH_RANGE, true)
      if net then
        wait = 0
        if IsControlJustPressed(0, ENTER_CONTROL) then
          local target = 0
          local stop = GetGameTimer() + 300
          while target == 0 and GetGameTimer() < stop do
            Wait(0)
            target = GetVehiclePedIsTryingToEnter(ped)
          end
          if target == 0 then target = nearestVehicle(ENTER_RANGE) end
          if target == veh and usable[net] then
            entering = { net = net, stop = GetGameTimer() + 3000 }
            setLock(net, false)
          end
        end
      end
    end
    Wait(wait)
  end
end)

CreateThread(function()
  local last = 0
  while Config.AutoLock.Enabled do
    Wait(200)
    local now = GetGameTimer()
    local current = netFor(GetVehiclePedIsIn(PlayerPedId(), false))

    if current ~= last then
      if usable[last] and not locks[last].locked then armed[last] = {} end
      last = current
    end
    armed[current] = nil

    for net, item in pairs(armed) do
      local veh = vehicleFor(net)
      local away = not veh or (gapTo(veh) > Config.AutoLock.Distance and IsVehicleSeatFree(veh, -1))
      if not away or now < (item.hold or 0) then
        item.since = nil
      else
        item.since = item.since or now
        if now - item.since >= Config.AutoLock.DelayMs and now >= (item.nextTry or 0) then
          item.nextTry = now + 3000
          TriggerServerEvent(EVENT .. 'autoLock', net)
        end
      end
    end
  end
end)

AddEventHandler('onResourceStop', function(name)
  if name ~= GetCurrentResourceName() then return end
  for net in pairs(locks) do
    local veh = vehicleFor(net)
    if veh then apply(veh, false) end
  end
end)
