local TARGET = 'ox_target'
local BONES = { 'door_dside_f', 'seat_dside_f' }

local function addOptions()
  if not Config.Target.Enabled or GetResourceState(TARGET) ~= 'started' then return end
  pcall(function()
    exports[TARGET]:addGlobalVehicle({
      {
        name = 'c7_vehiclelock_add',
        icon = 'fa-solid fa-lock',
        label = Config.Target.AddLabel,
        bones = BONES,
        distance = Config.Target.Distance,
        canInteract = function(veh) return VehicleLock.canAdd(veh) end,
        onSelect = function(data) VehicleLock.add(data.entity) end,
      },
      {
        name = 'c7_vehiclelock_remove',
        icon = 'fa-solid fa-lock-open',
        label = Config.Target.RemoveLabel,
        bones = BONES,
        distance = Config.Target.Distance,
        canInteract = function(veh) return VehicleLock.canRemove(veh) end,
        onSelect = function(data) VehicleLock.remove(data.entity) end,
      },
    })
    if not Config.SharedKeys.Enabled then return end
    exports[TARGET]:addGlobalPlayer({
      {
        name = 'c7_vehiclelock_give',
        icon = 'fa-solid fa-key',
        label = Config.Target.GiveLabel,
        distance = Config.Target.Distance,
        canInteract = function(ped) return VehicleLock.canGive(ped) end,
        onSelect = function(data) VehicleLock.giveTo(data.entity) end,
      },
      {
        name = 'c7_vehiclelock_take',
        icon = 'fa-solid fa-key',
        label = Config.Target.TakeLabel,
        distance = Config.Target.Distance,
        canInteract = function(ped) return VehicleLock.canTake(ped) end,
        onSelect = function(data) VehicleLock.takeFrom(data.entity) end,
      },
    })
  end)
end

CreateThread(addOptions)

AddEventHandler('onClientResourceStart', function(name)
  if name == TARGET then addOptions() end
end)
