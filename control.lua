-- Autonomous targeting. Once researched, a jet car carries a hidden turret for
-- each gun set to fire automatically. The game's own turret logic picks targets and
-- fires; this script only keeps the turrets on the car, feeds them, points the car's
-- visible gun, and shows a checkbox for each gun.
--
-- Quality. The game only scales a car's health and equipment grid, so this script
-- adds speed, and swaps in a version of the car with a bigger trunk.
--
-- Landing. A car that stops over clear ground lands, and takes off when it moves. The
-- hull never changes; the script draws the parts that do: the shadow slides under the
-- car, the wheels come down and the jet's glow goes out.
--
-- Remote. The spidertron remote also selects and sends jet cars. The game only does
-- that for spidertrons, so this script follows the remote's mouse buttons and steers
-- the cars. They fly over everything, so a straight line will do.
--
-- Colour. Each car keeps the colour set in its window, like a spidertron. The game
-- paints a car in its driver's colour while they are in it, so the script lends the
-- driver the car's colour for the ride and gives them their own back afterwards.

local TECHNOLOGY = "jet-car-autonomous-targeting"
local PANEL = "jet-car-panel"
local SWATCH = PANEL .. "-swatch"
local CHANNELS = {{name = "red", key = "r"}, {name = "green", key = "g"}, {name = "blue", key = "b"}}
local MAGAZINES = 2 -- kept in each turret; the rest stays in the car's ammo slot
-- In the order of the car's ammo slots. `round` is what the turret fires in place of
-- `item` (see data.lua). `auto` is the checkbox's starting state.
local GUNS = {
  {key = "machine-gun", turret = "jet-car-turret", auto = true},
  {
    key = "railgun",
    turret = "jet-car-railgun-turret",
    item = "railgun-ammo",
    round = "jet-car-railgun-round",
    auto = false
  }
}

local FLIGHT_TICKS = 30 -- time to land or take off
local SHADOW_IN_FLIGHT = {x = 0.6, y = 0.9} -- tiles away from the landed shadow
local DIRECTIONS = 64 -- pictures of the car, clockwise from north
local PARTS = {gear = "jet-car-gear-", gear_mask = "jet-car-gear-mask-", glow = "jet-car-glow-"}
local GEAR_STEPS = 8 -- pictures per direction, from folded to wheels down
local GLOW_FRAMES = 4
local GLOW_TICKS = 3 -- each glow picture stays this long
-- Just above "air-object", the car's own layer, so the wheels cover the hull.
local PARTS_LAYER = "air-entity-info-icon"
local LANDING_CHECK_TICKS = 15
local STOPPED = 0.001 -- tiles per tick
local SPEED_PER_LEVEL = 0.1 -- extra top speed for each quality level

local DEFAULT_COLOR = {r = 1, g = 0.55, b = 0.1, a = 0.5}

local REMOTE = "spidertron-remote"
local REMOTE_TECHNOLOGY = "jet-car-remote"
local SELECTION_COLOR = {r = 0.28, g = 1, b = 0.29} -- the remote's own green
local CALL_SPEED = 0.6 -- tiles per tick, about 130 km/h
local CALL_ACCELERATION = 0.01
local CALL_TURN = 0.02 -- full turns per tick
local CALL_STOP_DISTANCE = 0.3 -- tiles from the spot
local CALL_PASS_DISTANCE = 3 -- the same for a spot with another one after it
local CALL_SPACING = 3 -- tiles between cars sent to the same spot
local CALL_LOOKAHEAD = 32 -- tiles of map that must exist ahead of the car

-- storage.mounts: unit number -> what the script attached to a car:
--   car, height (0 landed, 1 flying), landing (boolean), color,
--   shadow, gear, gear_mask, glow (render objects),
--   auto (gun key -> checkbox state), turrets (gun key -> turret entity),
--   and route (list of positions) while the remote is flying the car.
-- storage.lent_colors: player index -> {car, lent, own} while a player is in a car.
-- storage.selections: player index -> unit number -> circle drawn around a car that
--   player selected with the remote.

-- Covers both cars and their bigger-trunk versions (see data.lua).
local function is_jet_car(entity)
  return entity and entity.valid and entity.type == "car" and entity.name:find("^jet%-car") ~= nil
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

local function attach_pictures(mount)
  if not (mount.shadow and mount.shadow.valid) then
    mount.height = 1
    mount.landing = false
    mount.shadow = rendering.draw_animation{
      animation = "jet-car-shadow",
      animation_speed = 0,
      target = shadow_target(mount.car, mount.height),
      surface = mount.car.surface
    }
  end
  for part, animation in pairs(PARTS) do
    if not (mount[part] and mount[part].valid) then
      mount[part] = rendering.draw_animation{
        animation = animation .. "0",
        animation_speed = 0,
        render_layer = PARTS_LAYER,
        target = mount.car,
        surface = mount.car.surface
      }
    end
  end
  mount.gear_mask.color = mount.color
  -- What the parts show now, so that they are only changed when needed.
  mount.frames = {}
  mount.flying = nil
end

-- Each part is four animations, for a quarter of the directions each (see data.lua).
local function show_part(mount, part, direction, frames_per_direction, frame)
  local quarter = math.floor(direction / DIRECTIONS * 4)
  local offset = (direction - quarter * DIRECTIONS / 4) * frames_per_direction + frame
  local shown = quarter * 1000 + offset
  if mount.frames[part] == shown then return end
  mount.frames[part] = shown
  mount[part].animation = PARTS[part] .. quarter
  mount[part].animation_offset = offset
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

-- The picture the game shows for a car heading this way. The camera looks down at 45
-- degrees, which squashes the pictures from north to south, so the game picks one
-- turned less than the car: number 6 of 64, not 8, for a car heading northeast.
local function picture_direction(orientation)
  local angle = orientation * 2 * math.pi
  local turned = math.atan2(math.sin(angle) * math.sqrt(0.5), math.cos(angle)) / (2 * math.pi)
  return math.floor(turned * DIRECTIONS + 0.5) % DIRECTIONS
end

local function animate(mount, tick)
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

  local direction = picture_direction(car.orientation)
  local step = math.floor((1 - mount.height) * (GEAR_STEPS - 1) + 0.5)
  if mount.frames.shadow ~= direction then
    mount.frames.shadow = direction
    shadow.animation_offset = direction
  end
  show_part(mount, "gear", direction, GEAR_STEPS, step)
  show_part(mount, "gear_mask", direction, GEAR_STEPS, step)
  -- The glow is drawn to fit the folded wheels.
  local flying = step == 0
  if mount.flying ~= flying then
    mount.flying = flying
    mount.glow.visible = flying
  end
  if flying then
    show_part(mount, "glow", direction, GLOW_FRAMES, math.floor(tick / GLOW_TICKS) % GLOW_FRAMES)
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
  if car.color then bigger.color = car.color end
  bigger.driver_is_gunner = car.driver_is_gunner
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

-- Colour

local function same_color(a, b)
  return math.abs(a.r - b.r) < 0.01 and math.abs(a.g - b.g) < 0.01 and math.abs(a.b - b.b) < 0.01
end

local function lend_color(player)
  local car = player.physical_vehicle
  local mount = is_jet_car(car) and storage.mounts[car.unit_number]
  if not mount then return end
  local loan = storage.lent_colors[player.index]
  storage.lent_colors[player.index] = {
    car = car, lent = mount.color, own = loan and loan.own or player.color
  }
  player.color = mount.color
end

-- Ends the loans of players who are no longer in the car, however they left it.
local function collect_colors()
  for index, loan in pairs(storage.lent_colors) do
    local player = game.get_player(index)
    if not player or not loan.car.valid or player.physical_vehicle ~= loan.car then
      storage.lent_colors[index] = nil
      -- If they changed their colour during the ride, that is their colour now.
      if player and same_color(player.color, loan.lent) then player.color = loan.own end
      local mount = loan.car.valid and storage.mounts[loan.car.unit_number]
      if mount then loan.car.color = mount.color end
      if player then lend_color(player) end -- they may have moved to another car
    end
  end
end

local function set_color(mount, color)
  mount.color = color
  mount.car.color = color
  mount.gear_mask.color = color
  for _, occupant in pairs{mount.car.get_driver() or false, mount.car.get_passenger() or false} do
    local player = occupant and (occupant.object_name == "LuaPlayer" and occupant or occupant.player)
    if player then lend_color(player) end
  end
end

-- Remote

local function is_empty(car)
  return not car.get_driver() and not car.get_passenger()
end

local function follow_route(mount)
  local car, route = mount.car, mount.route
  if not is_empty(car) then
    mount.route = nil -- whoever got in is driving now
    return
  end

  local dx, dy = route[1].x - car.position.x, route[1].y - car.position.y
  local distance = math.sqrt(dx * dx + dy * dy)
  if distance <= (route[2] and CALL_PASS_DISTANCE or CALL_STOP_DISTANCE) then
    table.remove(route, 1)
    if not route[1] then
      mount.route = nil
      car.speed = 0
    end
    return
  end

  local reach = math.min(CALL_LOOKAHEAD, distance) / distance
  local ahead = {x = car.position.x + dx * reach, y = car.position.y + dy * reach}
  if not car.surface.is_chunk_generated{math.floor(ahead.x / 32), math.floor(ahead.y / 32)} then
    car.surface.request_to_generate_chunks(ahead, 1)
    car.speed = 0
    return
  end

  local heading = math.atan2(dx, -dy) / (2 * math.pi)
  local turn = (heading - car.orientation + 0.5) % 1 - 0.5 -- the short way round
  car.orientation = (car.orientation + math.max(-CALL_TURN, math.min(CALL_TURN, turn))) % 1

  local speed = math.min(CALL_SPEED * (1 + SPEED_PER_LEVEL * car.quality.level), distance * 0.05)
  if math.abs(turn) > 0.1 then speed = math.min(speed, 0.1) end -- turn first, then go
  car.speed = math.min(speed, math.max(car.speed, 0) + CALL_ACCELERATION)
end

local function holds_remote(player)
  local stack = player.cursor_stack
  return stack and stack.valid_for_read and stack.name == REMOTE
    and player.force.technologies[REMOTE_TECHNOLOGY].researched
end

local function clear_selection(player)
  for _, circle in pairs(storage.selections[player.index] or {}) do
    if circle.valid then circle.destroy() end
  end
  storage.selections[player.index] = nil
end

local function select_cars(player, surface, area)
  local selection = storage.selections[player.index] or {}
  storage.selections[player.index] = selection
  for _, car in pairs(surface.find_entities_filtered{type = "car", area = area, force = player.force}) do
    local mount = is_jet_car(car) and storage.mounts[car.unit_number]
    if mount and not selection[car.unit_number] then
      selection[car.unit_number] = rendering.draw_circle{
        color = SELECTION_COLOR,
        radius = 1.8,
        width = 2,
        target = car,
        surface = surface,
        players = {player}
      }
    end
  end
end

-- Pressing the button starts a new selection, with the car under the cursor if there
-- is one. Letting go adds the cars in the dragged area.
script.on_event("jet-car-select", function(event)
  local player = game.get_player(event.player_index)
  if event.in_gui or not holds_remote(player) then return end
  clear_selection(player)
  local at = event.cursor_position
  select_cars(player, player.surface, {{at.x - 1, at.y - 1}, {at.x + 1, at.y + 1}})
end)

script.on_event({
  defines.events.on_player_selected_area, defines.events.on_player_alt_selected_area
}, function(event)
  local player = game.get_player(event.player_index)
  if event.item == REMOTE and holds_remote(player) then
    select_cars(player, event.surface, event.area)
  end
end)

-- The circles only show while the remote is in hand, but the cars stay selected.
script.on_event(defines.events.on_player_cursor_stack_changed, function(event)
  local selection = storage.selections[event.player_index]
  if not selection then return end
  local visible = holds_remote(game.get_player(event.player_index)) and true or false
  for _, circle in pairs(selection) do
    if circle.valid then circle.visible = visible end
  end
end)

local function send_cars(event, after_current_route)
  local player = game.get_player(event.player_index)
  if event.in_gui or not holds_remote(player) then return end
  local sent, occupied = 0, false
  for id in pairs(storage.selections[player.index] or {}) do
    local mount = storage.mounts[id]
    if not mount or not mount.car.valid then
      storage.selections[player.index][id] = nil
    elseif mount.car.surface == player.surface then
      if is_empty(mount.car) then
        sent = sent + 1
        -- One car goes to the spot itself, the others to its right and left in turn.
        local side = math.floor(sent / 2) * (sent % 2 == 0 and 1 or -1)
        local spot = {x = event.cursor_position.x + side * CALL_SPACING, y = event.cursor_position.y}
        if not (after_current_route and mount.route) then mount.route = {} end
        table.insert(mount.route, spot)
      else
        occupied = true
      end
    end
  end
  if sent > 0 or occupied then
    player.create_local_flying_text{
      text = {sent > 0 and "jet-car-remote.coming" or "jet-car-remote.occupied"},
      create_at_cursor = true
    }
  end
end

script.on_event("jet-car-send", function(event) send_cars(event, false) end)
script.on_event("jet-car-send-next", function(event) send_cars(event, true) end)

script.on_event(defines.events.on_player_driving_changed_state, function(event)
  collect_colors()
  lend_color(game.get_player(event.player_index))
end)

script.on_event(defines.events.on_player_joined_game, function(event)
  lend_color(game.get_player(event.player_index))
end)

-- Tracking cars

local function set_up(car)
  local mount = storage.mounts[car.unit_number] or {car = car}
  storage.mounts[car.unit_number] = mount
  if not mount.auto then
    mount.auto = {}
    for _, gun in pairs(GUNS) do mount.auto[gun.key] = gun.auto end
  end
  mount.turrets = mount.turrets or {}
  -- The game stores a car's colour in its item, so a car placed again keeps it.
  mount.color = mount.color or car.color or (car.last_user and car.last_user.color) or DEFAULT_COLOR
  car.color = mount.color
  set_speed(car)
  attach_pictures(mount)
  update_turrets(mount)
end

local function set_up_all()
  storage.mounts = storage.mounts or {}
  storage.selections = storage.selections or {}
  storage.lent_colors = storage.lent_colors or {}
  for _, surface in pairs(game.surfaces) do
    for _, car in pairs(surface.find_entities_filtered{type = "car"}) do
      if is_jet_car(car) then set_up(car) end
    end
  end
end

script.on_init(set_up_all)
script.on_configuration_changed(set_up_all)

script.on_event(defines.events.on_research_finished, function(event)
  if event.research.name == TECHNOLOGY then set_up_all() end
end)

script.on_event(defines.events.on_tick, function(event)
  collect_colors()
  for id, mount in pairs(storage.mounts) do
    local car = mount.car
    if not car.valid then
      -- The pictures go away with the car.
      for _, turret in pairs(mount.turrets) do
        if turret.valid then turret.destroy() end
      end
      storage.mounts[id] = nil
    else
      if mount.route then follow_route(mount) end
      if mount.shadow.valid then animate(mount, event.tick) end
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
  if not is_jet_car(event.entity) then return end
  set_up(fit_trunk(event.entity))
end
script.on_event(defines.events.on_built_entity, on_built, filters)
script.on_event(defines.events.on_robot_built_entity, on_built, filters)
script.on_event(defines.events.script_raised_built, on_built, filters)
script.on_event(defines.events.script_raised_revive, on_built, filters)

-- Picking the car up returns the turrets' ammo with it.
local function on_mined(event)
  local id = event.entity.unit_number
  local mount = is_jet_car(event.entity) and storage.mounts[id]
  if not mount then return end
  for _, gun in pairs(GUNS) do detach_turret(mount, gun, event.buffer) end
  storage.mounts[id] = nil
end
script.on_event(defines.events.on_player_mined_entity, on_mined, filters)
script.on_event(defines.events.on_robot_mined_entity, on_mined, filters)

-- The panel beside the car's own window: colour sliders, and a checkbox for each gun

-- Car colours are half transparent; the preview bar should not be.
local function solid(color)
  return {r = color.r, g = color.g, b = color.b}
end

local function opened_mount(player_index)
  local car = game.get_player(player_index).opened
  if not car or car.object_name ~= "LuaEntity" or not is_jet_car(car) then return end
  return storage.mounts[car.unit_number]
end

script.on_event(defines.events.on_gui_opened, function(event)
  local car = event.entity
  if not is_jet_car(car) then return end
  local relative = game.get_player(event.player_index).gui.relative
  if relative[PANEL] then relative[PANEL].destroy() end
  local mount = storage.mounts[car.unit_number]
  if not mount then return end
  local panel = relative.add{
    type = "frame",
    name = PANEL,
    direction = "vertical",
    caption = {"entity-name.jet-car"},
    anchor = {
      gui = defines.relative_gui_type.car_gui,
      position = defines.relative_gui_position.right,
      name = car.name
    }
  }

  panel.add{type = "label", caption = {"jet-car-gui.color"}, style = "caption_label"}
  local swatch = panel.add{type = "progressbar", name = SWATCH, value = 1}
  swatch.style.color = solid(mount.color)
  for _, channel in pairs(CHANNELS) do
    panel.add{type = "label", caption = {"jet-car-gui." .. channel.name}}
    panel.add{
      type = "slider",
      name = PANEL .. "-" .. channel.name,
      minimum_value = 0,
      maximum_value = 255,
      value_step = 1,
      value = math.floor(mount.color[channel.key] * 255 + 0.5)
    }
  end

  if not is_researched(car.force) then return end
  panel.add{type = "label", caption = {"jet-car-gui.auto-fire"}, style = "caption_label"}
  for slot, gun in pairs(GUNS) do
    if has_gun(car, slot) then
      panel.add{
        type = "checkbox",
        name = PANEL .. "-" .. gun.key,
        caption = {"jet-car-gui." .. gun.key},
        tooltip = {"jet-car-gui." .. gun.key .. "-tooltip"},
        state = mount.auto[gun.key]
      }
    end
  end
end)

script.on_event(defines.events.on_gui_value_changed, function(event)
  for _, channel in pairs(CHANNELS) do
    if event.element.name == PANEL .. "-" .. channel.name then
      local mount = opened_mount(event.player_index)
      if not mount then return end
      local color = {r = mount.color.r, g = mount.color.g, b = mount.color.b, a = mount.color.a}
      color[channel.key] = event.element.slider_value / 255
      set_color(mount, color)
      event.element.parent[SWATCH].style.color = solid(color)
    end
  end
end)

script.on_event(defines.events.on_gui_checked_state_changed, function(event)
  for _, gun in pairs(GUNS) do
    if event.element.name == PANEL .. "-" .. gun.key then
      local mount = opened_mount(event.player_index)
      if not mount then return end
      mount.auto[gun.key] = event.element.state
      update_turrets(mount)
    end
  end
end)
