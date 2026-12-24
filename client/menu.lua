if not (Config.Sounds.Enabled and Config.Sounds.PlayerChoice) then return end

local open = false

local function release()
  open = false
  SetNuiFocus(false, false)
end

local function openMenu()
  if open then return end
  open = true
  local near = VehicleLock.hornVehicle() ~= nil
  SendNUIMessage({
    action = 'openMenu', sounds = Config.Sounds.List, mine = VehicleLock.soundId(),
    near = near, volume = Config.Sounds.Volume, theme = Config.Theme,
  })
  SetNuiFocus(true, true)

  CreateThread(function()
    while open do
      Wait(300)
      if open and IsEntityDead(PlayerPedId()) then
        SendNUIMessage({ action = 'closeMenu' })
        release()
      end
      local now = VehicleLock.hornVehicle() ~= nil
      if open and now ~= near then
        near = now
        SendNUIMessage({ action = 'nearVehicle', near = near })
      end
    end
  end)
end

RegisterNUICallback('closeMenu', function(_, done)
  release()
  done({})
end)

RegisterNUICallback('pickSound', function(data, done)
  if open then VehicleLock.pickSound(data.id) end
  done({})
end)

RegisterNUICallback('previewHorn', function(data, done)
  local veh = open and VehicleLock.hornVehicle()
  if veh then CreateThread(function() VehicleLock.beep(veh, data.locked and 1 or 2) end) end
  done({})
end)

RegisterCommand(Config.Commands.Sound, function(_, args)
  if not args[1] then return openMenu() end
  local sound = Config.Sounds.List[math.tointeger(tonumber(args[1])) or 0]
  if not sound then
    return VehicleLock.notify('error', ('Pick a number from 1 to %d.'):format(#Config.Sounds.List))
  end
  VehicleLock.pickSound(sound.id)
  VehicleLock.notify('success', ('Your lock sound is now %s.'):format(sound.name))
  if not sound.horn then
    SendNUIMessage({ action = 'playSound', src = sound.lock, volume = Config.Sounds.Volume })
  end
end, false)

TriggerEvent('chat:addSuggestion', '/' .. Config.Commands.Sound, 'Pick the sound your vehicle makes when it locks', {
  { name = 'number', help = 'Leave it empty to open the menu' },
})

AddEventHandler('onResourceStop', function(name)
  if name == GetCurrentResourceName() and open then release() end
end)
