-- Autonomous targeting. Once researched, a hover car carries a hidden turret for
-- each gun set to fire automatically. The game's own turret logic picks targets and
-- fires; this script only keeps the turrets on the car, feeds them, points the car's
-- visible gun, and shows a checkbox for each gun.
--
-- Quality. The game only scales a car's health and equipment grid, so this script
-- adds speed, and swaps in a version of the car with a bigger trunk.
--
-- Landing. A car that stops over clear ground lands, and takes off when it moves.
-- Only its shadow moves: apart from the car in flight, under it when landed.

local TECHNOLOGY = "hover-car-autonomous-targeting"
local PANEL = "hover-car-targeting"
local MAGAZINES = 2 -- kept in each turret; the rest stays in the car's ammo slot
-- In the order of the car's ammo slots. `round` is what the turret fires in place of
-- `item` (see data.lua). `auto` is the checkbox's starting state.
local GUNS = {
  {key = "machine-gun", turret = "hover-car-turret", auto = true},
  {
    key = "railgun",
    turret = "hover-car-railgun-turret",
    item = "railgun-ammo",
    round = "hover-car-railgun-round",
    auto = false
  }
}

local FLIGHT_TICKS = 30 -- time to land or take off
local SHADOW_IN_FLIGHT = {x = 0.6, y = 0.9} -- tiles away from the landed shadow
local SHADOW_DIRECTIONS = 64
local LANDING_CHECK_TICKS = 15
local STOPPED = 0.001 -- tiles per tick
local SPEED_PER_LEVEL = 0.1 -- extra top speed for each quality level

-- storage.mounts: unit number -> what the script attached to a car:
--   car, shadow (render object), height (0 landed, 1 flying), landing (boolean),
--   auto (gun key -> checkbox state) and turrets (gun key -> turret entity).

-- Covers both cars and their bigger-trunk versions (see data.lua).
local function is_hover_car(entity)
  return entity and entity.type == "car" and entity.name:find("^hover%-car") ~= nil
end

local function is_researched(force)
  return force.technologies[TECHNOLOGY].researched
end

-- Turrets

local function magazine_slot(turret)
  return turret.get_inventory(defines.inventory.turret_ammo)[1]
end

local function has_gun(car, slot)
  return slot <= #car.get_inventory(defines.inventory.car_ammo)
end

-- Removes a gun's turret and hands its ammo to `receiver` (a car or an inventory).
local function detach_turret(mount, gun, receiver)
  local turret = mount.turrets[gun.key]
  mount.turrets[gun.key] = nil
  if not turret or not turret.valid then return end
  local loaded = magazine_slot(turret)
  if loaded.valid_for_read then
    if gun.round then
      receiver.insert{name = gun.item, count = loaded.count, quality = loaded.quality}
    else
      receiver.insert(loaded)
    end
  end
  turret.destroy()
end

-- Adds or removes turrets so that they match the car's guns and checkboxes.
local function update_turrets(mount)
  local car = mount.car
  if not is_researched(car.force) then return end
  for slot, gun in pairs(GUNS) do
    if not mount.auto[gun.key] then
      detach_turret(mount, gun, car)
    elseif not mount.turrets[gun.key] and has_gun(car, slot) then
      local turret = car.surface.create_entity{
        name = gun.turret, position = car.position, force = car.force, quality = car.quality
      }
      if turret then
        turret.destructible = false
        mount.turrets[gun.key] = turret
      end
    end
  end
end

local function reload(car, turret, slot, gun)
  local loaded = magazine_slot(turret)
  if loaded.valid_for_read and loaded.count >= MAGAZINES then return end
  local spare = car.get_inventory(defines.inventory.car_ammo)[slot]
  if not spare.valid_for_read then return end
  if not gun.round then
    loaded.transfer_stack(spare, 1)
  elseif spare.name == gun.item then
    if not loaded.valid_for_read then
      loaded.set_stack{name = gun.round, count = 1, quality = spare.quality}
    elseif loaded.quality.name == spare.quality.name then
      loaded.count = loaded.count + 1
    else
      return
    end
    spare.count = spare.count - 1
  end
end

local function is_shooting(occupant)
  return occupant and occupant.shooting_state.state ~= defines.shooting.not_shooting
end

local function aim_visible_gun(car, target)
  -- Leave the gun alone while someone in the car is firing it.
  if not target or is_shooting(car.get_driver()) or is_shooting(car.get_passenger()) then return end
  local dx = target.position.x - car.position.x
  local dy = target.position.y - car.position.y
  local orientation = math.atan2(dx, -dy) / (2 * math.pi) -- 0 is north, clockwise
  car.relative_turret_orientation = (orientation - car.orientation) % 1
end

-- Landing

local function shadow_target(car, height)
  return {entity = car, offset = {SHADOW_IN_FLIGHT.x * height, SHADOW_IN_FLIGHT.y * height}}
end

local function attach_shadow(mount)
  if mount.shadow and mount.shadow.valid then return end
  mount.height = 1
  mount.landing = false
  mount.direction = nil
  mount.shadow = rendering.draw_animation{
    animation = "hover-car-shadow",
    animation_speed = 0,
    target = shadow_target(mount.car, mount.height),
    surface = mount.car.surface
  }
end

-- True over ground a normal car could stand on: no water, cliffs or buildings.
local function can_land(car)
  return car.surface.can_place_entity{
    name = "car",
    position = car.position,
    force = car.force,
    build_check_type = defines.build_check_type.script
  }
end

local function move_shadow(mount, tick)
  local car, shadow = mount.car, mount.shadow
  if math.abs(car.speed) > STOPPED then
    mount.landing = false
  elseif (tick + car.unit_number) % LANDING_CHECK_TICKS == 0 then
    mount.landing = can_land(car)
  end

  local goal = mount.landing and 0 or 1
  if mount.height ~= goal then
    local step = 1 / FLIGHT_TICKS
    if mount.height < goal then
      mount.height = math.min(goal, mount.height + step)
    else
      mount.height = math.max(goal, mount.height - step)
    end
    shadow.target = shadow_target(car, mount.height)
  end

  local direction = math.floor(car.orientation * SHADOW_DIRECTIONS + 0.5) % SHADOW_DIRECTIONS
  if mount.direction ~= direction then
    mount.direction = direction
    shadow.animation_offset = direction
  end
end

-- Quality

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

-- Tracking cars

local function set_up(car)
  local mount = storage.mounts[car.unit_number] or {car = car}
  storage.mounts[car.unit_number] = mount
  if not mount.auto then
    mount.auto = {}
    for _, gun in pairs(GUNS) do mount.auto[gun.key] = gun.auto end
  end
  mount.turrets = mount.turrets or {}
  set_speed(car)
  attach_shadow(mount)
  update_turrets(mount)
end

-- Saves from before 0.4.0 kept one turret and one checkbox per car.
local function upgrade_old_save()
  local switched_off = storage.switched_off or {}
  for id, mount in pairs(storage.mounts) do
    if not mount.auto then
      mount.auto = {["machine-gun"] = not switched_off[id], railgun = false}
      mount.turrets = {["machine-gun"] = mount.turret}
      mount.turret = nil
    end
  end
  storage.switched_off = nil
end

local function set_up_all()
  storage.mounts = storage.mounts or {}
  upgrade_old_save()
  for _, surface in pairs(game.surfaces) do
    for _, car in pairs(surface.find_entities_filtered{type = "car"}) do
      if is_hover_car(car) then set_up(car) end
    end
  end
end

script.on_init(set_up_all)
script.on_configuration_changed(set_up_all)

script.on_event(defines.events.on_research_finished, function(event)
  if event.research.name == TECHNOLOGY then set_up_all() end
end)

script.on_event(defines.events.on_tick, function(event)
  for id, mount in pairs(storage.mounts) do
    local car = mount.car
    if not car.valid then
      -- The shadow goes away with the car.
      for _, turret in pairs(mount.turrets) do
        if turret.valid then turret.destroy() end
      end
      storage.mounts[id] = nil
    else
      if mount.shadow.valid then move_shadow(mount, event.tick) end
      local target
      for slot, gun in pairs(GUNS) do
        local turret = mount.turrets[gun.key]
        if turret and turret.valid then
          turret.teleport(car.position)
          reload(car, turret, slot, gun)
          target = target or turret.shooting_target
        end
      end
      aim_visible_gun(car, target)
    end
  end
end)

local filters = {{filter = "type", type = "car"}}

local function on_built(event)
  if not is_hover_car(event.entity) then return end
  set_up(fit_trunk(event.entity))
end
script.on_event(defines.events.on_built_entity, on_built, filters)
script.on_event(defines.events.on_robot_built_entity, on_built, filters)
script.on_event(defines.events.script_raised_built, on_built, filters)
script.on_event(defines.events.script_raised_revive, on_built, filters)

-- Picking the car up returns the turrets' ammo with it.
local function on_mined(event)
  local id = event.entity.unit_number
  local mount = is_hover_car(event.entity) and storage.mounts[id]
  if not mount then return end
  for _, gun in pairs(GUNS) do detach_turret(mount, gun, event.buffer) end
  storage.mounts[id] = nil
end
script.on_event(defines.events.on_player_mined_entity, on_mined, filters)
script.on_event(defines.events.on_robot_mined_entity, on_mined, filters)

-- The checkboxes, in a panel beside the car's own window

script.on_event(defines.events.on_gui_opened, function(event)
  local car = event.entity
  if not is_hover_car(car) then return end
  local relative = game.get_player(event.player_index).gui.relative
  if relative[PANEL] then relative[PANEL].destroy() end
  local mount = storage.mounts[car.unit_number]
  if not mount or not is_researched(car.force) then return end
  local panel = relative.add{
    type = "frame",
    name = PANEL,
    direction = "vertical",
    caption = {"hover-car-gui.title"},
    anchor = {
      gui = defines.relative_gui_type.car_gui,
      position = defines.relative_gui_position.right,
      name = car.name
    }
  }
  for slot, gun in pairs(GUNS) do
    if has_gun(car, slot) then
      panel.add{
        type = "checkbox",
        name = PANEL .. "-" .. gun.key,
        caption = {"hover-car-gui." .. gun.key},
        tooltip = {"hover-car-gui." .. gun.key .. "-tooltip"},
        state = mount.auto[gun.key]
      }
    end
  end
end)

script.on_event(defines.events.on_gui_checked_state_changed, function(event)
  for _, gun in pairs(GUNS) do
    if event.element.name == PANEL .. "-" .. gun.key then
      local car = game.get_player(event.player_index).opened
      if not car or car.object_name ~= "LuaEntity" or not is_hover_car(car) then return end
      local mount = storage.mounts[car.unit_number]
      if not mount then return end
      mount.auto[gun.key] = event.element.state
      update_turrets(mount)
    end
  end
end)
