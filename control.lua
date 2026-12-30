-- Autonomous targeting. Once researched, every hover car carries a hidden gun
-- turret. The game's own turret logic picks targets and fires; this script only
-- keeps the turret on the car, feeds it, points the car's visible gun, and shows
-- the checkbox that switches it off.
--
-- Quality. The game only scales a car's health and equipment grid, so this script
-- adds speed, and swaps in a version of the car with a bigger trunk.

local TECHNOLOGY = "hover-car-autonomous-targeting"
local TURRET = "hover-car-turret"
local PANEL = "hover-car-targeting"
local MAGAZINES = 2 -- kept in the turret; the rest stays in the car's ammo slot
local SPEED_PER_LEVEL = 0.1 -- extra top speed for each quality level

-- Covers both cars and their bigger-trunk versions (see data.lua).
local function is_hover_car(entity)
  return entity and entity.type == "car" and entity.name:find("^hover%-car") ~= nil
end

local function magazine_slot(turret)
  return turret.get_inventory(defines.inventory.turret_ammo)[1]
end

local function is_researched(force)
  return force.technologies[TECHNOLOGY].researched
end

-- storage.mounts: unit number -> {car, turret} for cars that are targeting.
-- storage.switched_off: unit number -> true, for cars whose checkbox is cleared.
local function attach_turret(car)
  local id = car.unit_number
  if storage.mounts[id] or storage.switched_off[id] or not is_researched(car.force) then return end
  local turret = car.surface.create_entity{
    name = TURRET, position = car.position, force = car.force, quality = car.quality
  }
  if not turret then return end
  turret.destructible = false
  storage.mounts[id] = {car = car, turret = turret}
end

-- Removes the turret and hands its magazines to `receiver` (a car or an inventory).
local function detach_turret(car, receiver)
  local mount = storage.mounts[car.unit_number]
  if not mount then return end
  storage.mounts[car.unit_number] = nil
  if not mount.turret.valid then return end
  local loaded = magazine_slot(mount.turret)
  if loaded.valid_for_read then receiver.insert(loaded) end
  mount.turret.destroy()
end

local function set_speed(car)
  -- Top speed follows the square root of engine power, hence the square.
  car.effectivity_modifier = (1 + SPEED_PER_LEVEL * car.quality.level) ^ 2
end

-- Replaces a newly placed car with the version whose trunk fits its quality.
local function fit_trunk(car)
  local name = car.name .. "-" .. car.quality.name
  if not prototypes.entity[name] then return car end
  local bigger = car.surface.create_entity{
    name = name, position = car.position, force = car.force, quality = car.quality
  }
  if not bigger then return car end
  bigger.orientation = car.orientation
  bigger.health = car.health
  bigger.last_user = car.last_user
  for _, equipment in pairs(car.grid.equipment) do
    local copy = bigger.grid.put{
      name = equipment.name, quality = equipment.quality, position = equipment.position
    }
    if copy then
      if equipment.energy > 0 then copy.energy = equipment.energy end
      if equipment.shield > 0 then copy.shield = equipment.shield end
    end
  end
  car.destroy()
  return bigger
end

local function set_up_all()
  storage.mounts = storage.mounts or {}
  storage.switched_off = storage.switched_off or {}
  for _, surface in pairs(game.surfaces) do
    for _, car in pairs(surface.find_entities_filtered{type = "car"}) do
      if is_hover_car(car) then
        set_speed(car)
        attach_turret(car)
      end
    end
  end
end

local function reload(car, turret)
  local loaded = magazine_slot(turret)
  if loaded.valid_for_read and loaded.count >= MAGAZINES then return end
  local spare = car.get_inventory(defines.inventory.car_ammo)[1]
  if spare.valid_for_read then loaded.transfer_stack(spare, 1) end
end

local function is_shooting(occupant)
  return occupant and occupant.shooting_state.state ~= defines.shooting.not_shooting
end

local function aim_visible_gun(car, turret)
  local target = turret.shooting_target
  -- Leave the gun alone while someone in the car is firing it.
  if not target or is_shooting(car.get_driver()) or is_shooting(car.get_passenger()) then return end
  local dx = target.position.x - car.position.x
  local dy = target.position.y - car.position.y
  local orientation = math.atan2(dx, -dy) / (2 * math.pi) -- 0 is north, clockwise
  car.relative_turret_orientation = (orientation - car.orientation) % 1
end

script.on_init(set_up_all)
script.on_configuration_changed(set_up_all)

script.on_event(defines.events.on_research_finished, function(event)
  if event.research.name == TECHNOLOGY then set_up_all() end
end)

script.on_event(defines.events.on_tick, function()
  for id, mount in pairs(storage.mounts) do
    local car, turret = mount.car, mount.turret
    if car.valid and turret.valid then
      turret.teleport(car.position)
      reload(car, turret)
      aim_visible_gun(car, turret)
    else
      if turret.valid then turret.destroy() end
      storage.mounts[id] = nil
      if car.valid then attach_turret(car) end
    end
  end
end)

local filters = {{filter = "type", type = "car"}}

local function on_built(event)
  if not is_hover_car(event.entity) then return end
  local car = fit_trunk(event.entity)
  set_speed(car)
  attach_turret(car)
end
script.on_event(defines.events.on_built_entity, on_built, filters)
script.on_event(defines.events.on_robot_built_entity, on_built, filters)
script.on_event(defines.events.script_raised_built, on_built, filters)
script.on_event(defines.events.script_raised_revive, on_built, filters)

local function on_mined(event)
  if not is_hover_car(event.entity) then return end
  detach_turret(event.entity, event.buffer)
  storage.switched_off[event.entity.unit_number] = nil
end
script.on_event(defines.events.on_player_mined_entity, on_mined, filters)
script.on_event(defines.events.on_robot_mined_entity, on_mined, filters)

-- The checkbox, in a panel beside the car's own window.
script.on_event(defines.events.on_gui_opened, function(event)
  if not is_hover_car(event.entity) then return end
  local relative = game.get_player(event.player_index).gui.relative
  if relative[PANEL] then relative[PANEL].destroy() end
  if not is_researched(event.entity.force) then return end
  local panel = relative.add{
    type = "frame",
    name = PANEL,
    caption = {"hover-car-gui.title"},
    anchor = {
      gui = defines.relative_gui_type.car_gui,
      position = defines.relative_gui_position.right,
      name = event.entity.name
    }
  }
  panel.add{
    type = "checkbox",
    name = PANEL,
    caption = {"hover-car-gui.auto-target"},
    state = not storage.switched_off[event.entity.unit_number]
  }
end)

script.on_event(defines.events.on_gui_checked_state_changed, function(event)
  if event.element.name ~= PANEL then return end
  local car = game.get_player(event.player_index).opened
  if not car or car.object_name ~= "LuaEntity" or not is_hover_car(car) then return end
  if event.element.state then
    storage.switched_off[car.unit_number] = nil
    attach_turret(car)
  else
    storage.switched_off[car.unit_number] = true
    detach_turret(car, car)
  end
end)
