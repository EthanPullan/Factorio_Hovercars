-- Two vehicles share all of this: the jet car and the jet tank. "Car" below means either.
-- What differs between them is in KINDS.
--
-- Autonomous targeting. Once researched, a jet car carries a hidden turret for
-- each gun set to fire automatically. The game's own turret logic picks targets and
-- fires; this script only keeps the turrets on the car, feeds them, points the car's
-- visible gun, and shows a checkbox for each gun.
--
-- Weapons and quality. A car's guns and trunk size are fixed in its prototype, so there
-- is a hidden car for each combination (see data.lua). Fitting a gun in the weapon slot,
-- or placing a higher quality car, swaps the car for the right one and moves everything
-- in it across. The script also adds speed for quality; the game does health and grid.
--
-- Add-ons. Tungsten plating undoes part of the physical damage a car takes. Storm
-- charging gives cars on Fulgora a chance to fill their batteries during a storm. The
-- fusion drive keeps a reactor in the fuel slot, which never runs out. Other fuel can take
-- its place. The game cannot lock a slot, so a reactor that is taken out goes straight back.
--
-- Landing. A car that stops over clear ground lands, and takes off when it moves. The
-- hull never changes; the script draws the parts that do: the shadow slides under the
-- car, the wheels come down and the jet goes out.
--
-- Artillery. The jet tank's artillery gun rises out of the turret to fire. The game itself
-- waits for it, as the gun has a warmup (see data.lua). The script draws the gun, and the
-- recoil, flash, smoke and dust of each shot.
--
-- Siege mode. A parked jet tank raises small walls. Once they are up it takes less damage, its
-- shields charge faster, and it slowly explores the map in its artillery's range. Artillery fires
-- at bases that are not on the map yet, but not where the game has made no land so far. Siege
-- mode ends when the tank takes off.
--
-- Remote. The game's spidertron remote only works on spidertrons, so each car has a
-- hidden one, its pilot, in the same place. The remote selects the pilot and sets its
-- destinations, and this script flies the car there. Cars fly over everything, so a
-- straight line will do.
--
-- Colour. Each car keeps the colour set in its window, like a spidertron. The game
-- paints a car in its driver's colour while they are in it, so the script lends the
-- driver the car's colour for the ride and gives them their own back afterwards.

local TARGETING_TECHNOLOGY = "jet-car-autonomous-targeting"
local PANEL = "jet-car-panel"
local BONUS = "jet-car-bonus"
local SWATCH = PANEL .. "-swatch"
local CHANNELS = {{name = "red", key = "r"}, {name = "green", key = "g"}, {name = "blue", key = "b"}}
local MAGAZINES = 2 -- most that a turret holds copies of
local RELOAD_BELOW = 2 -- magazines left in a car's ammo slot
local CHECK_TICKS = 10 -- how often to reload, and to look for new fuel and engine tuning
-- The guns of each vehicle, in the order of its ammo slots, for ammo of this `category`.
-- `weapon` is the item that adds the gun in weapon slot `fit`, once `technology` is
-- researched, if it needs any. The turret fires `round` in place of `item`, or a round named
-- after the ammo with `round_prefix` (see data.lua). A gun with `unlocked_by` is on every
-- vehicle once that is researched; `gun` is its prototype. `parked` guns only fire while the vehicle is on the
-- ground. `auto` is the checkbox's starting state. `icon` is for guns that can't be taken out.
local CAR_GUNS = {
  {key = "machine-gun", category = "bullet", icon = "vehicle-machine-gun", turret = "jet-car-turret", auto = true},
  {
    key = "railgun",
    fit = 1,
    category = "railgun",
    weapon = "railgun",
    technology = "jet-car-railgun",
    turret = "jet-car-railgun-turret",
    item = "railgun-ammo",
    round = "jet-car-railgun-round",
    auto = false
  },
  {
    key = "tesla",
    fit = 1,
    category = "tesla",
    weapon = "teslagun",
    technology = "jet-car-tesla",
    turret = "jet-car-tesla-turret",
    auto = false
  }
}
local TANK_GUNS = {
  {
    key = "cannon", category = "cannon-shell", icon = "tank-cannon", turret = "jet-tank-cannon-turret",
    round_prefix = "jet-tank-round-", auto = false
  },
  {
    key = "shotgun", category = "shotgun-shell", icon = "combat-shotgun", turret = "jet-tank-shotgun-turret",
    round_prefix = "jet-tank-round-", auto = true
  },
  {
    key = "flamethrower", category = "flamethrower", icon = "tank-flamethrower",
    turret = "jet-tank-flamethrower-turret", auto = false
  },
  {
    key = "railgun", fit = 1, category = "railgun", weapon = "railgun", technology = "jet-car-railgun",
    turret = "jet-car-railgun-turret", item = "railgun-ammo", round = "jet-car-railgun-round", auto = false
  },
  {
    key = "tesla", fit = 2, category = "tesla", weapon = "teslagun", technology = "jet-car-tesla",
    turret = "jet-car-tesla-turret", auto = false
  },
  {
    key = "artillery", category = "artillery-shell", icon = "artillery-turret", unlocked_by = "jet-tank-artillery",
    gun = "jet-tank-artillery", turret = "jet-tank-artillery-turret", parked = true,
    auto = false
  }
}
-- What differs between the jet vehicles, by the name of their item. Their versions' names
-- (see data.lua) start with it.
--   guns: as above
--   shadow: tiles between the landed shadow and the one in flight
--   gun_shadow: the animation of the gun's shadow, if it has one of its own
--   siege: whether it has a siege mode when parked
--   refuels: whether it takes fuel out of its trunk
--   acid_research: whether the acid resistance research works on it
--   version: what the names of the versions with added guns or quality start with
--   pilot: the hidden spidertron for the remote
--   ground: the vehicle that must fit where this one lands
--   parts: the moving parts' animations, after the kind's name, and their layer
--   nozzles: where each flame starts on the hull's picture: the middle, how far it moves from
--     there as the vehicle turns, and how far to the side of that it is
--   flame_under: the layer of a flame that the hull hides
--   call_speed: tiles per tick when the remote flies it
local KINDS = {
  ["jet-car"] = {
    name = "jet-car",
    guns = CAR_GUNS,
    shadow = {x = 0.6, y = 0.9},
    version = "jet-car",
    pilot = "jet-car-pilot",
    ground = "car",
    parts = {gear = "-gear-", gear_mask = "-gear-mask-"},
    parts_layer = "air-entity-info-icon", -- just above the car's own, so the wheels cover the hull
    nozzles = {{x = 0.07, y = -0.313, across = 1.589, down = 1.124, side = 0, side_down = 0}},
    flame_under = "smoke",
    call_speed = 0.6 -- about 130 km/h
  },
  ["jet-tank"] = {
    name = "jet-tank",
    guns = TANK_GUNS,
    shadow = {x = 0.6, y = 0.9},
    siege = true,
    refuels = true,
    acid_research = true,
    gun_shadow = "jet-tank-gun-shadow",
    version = "jet-tank-flying",
    pilot = "jet-tank-pilot",
    ground = "tank",
    parts = {gear = "-body-", gear_mask = "-body-mask-"},
    parts_layer = "smoke", -- just below the tank's own, which only has the turret
    nozzles = {
      {x = 0.008, y = -0.241, across = 1.8, down = 1.273, side = -0.37, side_down = -0.262},
      {x = 0.008, y = -0.241, across = 1.8, down = 1.273, side = 0.37, side_down = 0.262}
    },
    flame_under = "projectile",
    call_speed = 0.43
  }
}
local WEAPON_SLOT = PANEL .. "-weapon"
local GUNNER_BOXES = {
  {name = "without-gunner", key = "without_gunner"}, {name = "with-gunner", key = "with_gunner"}
}

local PLATING_TECHNOLOGY = "jet-car-plating"
local PLATING = 0.6 -- share of physical damage it stops

local STORM_TECHNOLOGY = "jet-car-storm-charging"
local STORM_PLANET = "fulgora"
local STORM_ROLL_TICKS = 10 * 60
local STORM_CHANCE = 0.25
local STORM_CHARGE = 0.2 -- share of each battery's capacity

local RETREAT_TECHNOLOGY = "jet-car-retreat"
local RETREAT_BELOW = 0.25 -- share of full health
local RETREAT_COOLDOWN = 60 * 60 -- ticks after a retreat ends before the next one
local RETREAT_DISTANCE = 20 -- tiles from home within which a car stays put
local HOME = PANEL .. "-home"
local HOME_BUTTON = PANEL .. "-set-home"
local RETREAT = PANEL .. "-retreat"

local FUSION_TECHNOLOGY = "jet-car-fusion"
local FUSION_REACTOR = "jet-car-fusion-reactor"
local GRID_REACTOR = "fusion-reactor-equipment" -- the drive gives the grid as much power as this
local GRID_TICKS = 5 -- how often; an exoskeleton only holds enough for 10

local FLIGHT_TICKS = 30 -- time to land or take off
local DIRECTIONS = 64 -- pictures of the car, clockwise from north
local FLAME_PARTS = {"flame", "flame_2"} -- one for each nozzle
-- What comes out of the jet for each fuel. Fuels from other mods get the default flame in
-- their own glow colour, if they have one. It also shows when nothing is burning.
local FLAMES = {
  ["wood"] = "smoky", ["coal"] = "smoky", ["carbon"] = "smoky", ["tree-seed"] = "smoky",
  ["spoilage"] = "organic", ["biter-egg"] = "organic", ["pentapod-egg"] = "organic",
  ["yumako"] = "organic", ["yumako-mash"] = "organic", ["yumako-seed"] = "organic",
  ["jellynut"] = "organic", ["jelly"] = "organic", ["jellynut-seed"] = "organic",
  ["solid-fuel"] = "solid", ["rocket-fuel"] = "rocket", ["nuclear-fuel"] = "nuclear",
  [FUSION_REACTOR] = "fusion"
}
local DEFAULT_FLAME_COLOR = {r = 0.35, g = 0.6, b = 1}
local WHITE = {r = 1, g = 1, b = 1}
local GEAR_STEPS = 8 -- pictures per direction, from folded to wheels down
local FLAME_FRAMES = 16
local FLAME_CENTER = 2.125 -- tiles from the nozzle to the middle of the flame's picture
local FLAME_TICKS = 3 -- each picture of the flame stays this long
-- Just above "air-object", the vehicles' own layer.
local PARTS_LAYER = "air-entity-info-icon"
local LANDING_CHECK_TICKS = 15
local STOPPED = 0.001 -- tiles per tick
local ARTILLERY_WARMUP = 30 -- ticks from ordering a shot to the shot (see data.lua)
local GUN_READY = 6 -- the gun's picture when it is up, counted from hidden
local GUN_STEPS = 11 -- pictures per direction
local GUN_STAYS = 120 -- ticks that the gun stays up after it was last needed
local RECOIL = {{step = 7, ticks = 5}, {step = 8, ticks = 6}, {step = 9, ticks = 8}, {step = 10, ticks = 9}}
local RECOIL_TICKS = 28
local MUZZLE = {x = 0.008, y = -1.926, across = 2.02, down = 1.429} -- like a nozzle in KINDS
-- What a shot plays. `back` is how far behind the muzzle it starts, in barrel lengths, and
-- `center` how many tiles its picture's middle is ahead of there.
local SHOT_EFFECTS = {
  {animation = "jet-tank-gun-dust", frames = 24, ticks = 3, layer = "projectile"},
  {
    animation = "jet-tank-gun-smoke", frames = 32, ticks = 4, layer = "air-entity-info-icon",
    back = 0.2, center = 1.8125
  },
  {
    animation = "jet-tank-gun-flash", frames = 12, ticks = 2, layer = "air-entity-info-icon",
    back = 0.55, center = 1.375
  }
}
-- Siege mode, for vehicles with `siege` in KINDS
local SIEGE_TICKS = 30 -- time to lower the walls once parked
local UNSIEGE_TICKS = 6 -- and to pull them up again
local WALL_STEPS = 6 -- pictures per direction, from just out to down
local SIEGE_HARDENING = 0.25 -- share of any damage it stops, after armor and plating
local SIEGE_SHIELDS = 1 -- extra shield charge, compared to what the shields gain by themselves
local SCOUT_TICKS = 20 -- ticks for each chunk of map
local HINT_TICKS = 60 -- how often at most to say that a gun needs a parked vehicle
local SPEED_PER_LEVEL = 0.1 -- extra top speed for each quality level
local TUNING_TECHNOLOGY = "jet-car-engine-tuning"
local SPEED_PER_TUNING = 0.035 -- extra top speed for each level of that research
local BRAKING_TECHNOLOGY = "jet-car-braking"
local BRAKES_PER_LEVEL = 0.4 -- extra braking for each level of that research
local ACID_TECHNOLOGY = "jet-tank-acid-resistance"
local ACID_PER_LEVEL = 0.2 -- share that each level stops of the acid damage still left

local CHEST = "steel-chest" -- for what no longer fits in a smaller trunk

local DEFAULT_COLOR = {r = 1, g = 0.55, b = 0.1, a = 0.5}

local REMOTE_TECHNOLOGY = "jet-car-remote"
local CALL_ACCELERATION = 0.01
local CALL_TURN = 0.02 -- full turns per tick
local CALL_STOP_DISTANCE = 0.3 -- tiles from the spot
local CALL_PASS_DISTANCE = 3 -- the same for a spot with another one after it
local FOLLOW_DISTANCE = 5 -- tiles from whoever it follows
local CALL_LOOKAHEAD = 32 -- tiles of map that must exist ahead of the car

-- storage.mounts: unit number -> what the script attached to a car:
--   car, height (0 landed, 1 flying), landing (boolean), color,
--   shadow, gun_shadow, gear, gear_mask, walls, rings, flame, flame_2 (render objects),
--   fuel (that the flame is for, false for none),
--   reactor (whether it is in the fuel slot, nil before the research),
--   auto (gun key -> checkbox state), with_gunner and without_gunner (the same),
--   turrets (gun key -> turret entity),
--   rounds (gun key -> rounds that turret held after it was last loaded),
--   weapon_qualities (gun key -> quality of that gun, for the added ones),
--   health (as of the last tick, or the last hit in this one),
--   home ({surface index, x, y}), retreat (checkbox state), retreated (whether it has
--   since its health was last above the limit), retreating (while it does),
--   risen (what the artillery gun does: `up` from 0 to 1, the ticks it was `needed` last and
--   of the last `shot`, whether it was `parked`, `shells` on board, the gun to `reselect`,
--   `aim` of its hidden turret, and its render objects `gun` and `shadow`),
--   siege (how far down the walls are, 0 to 1), shields (piece of equipment -> its charge, in
--   siege mode), scouted (chunks done around `scout_center`),
--   artillery_leaves (tick by which the shell that its hidden turret took is on its way),
--   next_hint (tick from which to say again that a gun needs a parked vehicle),
--   next_retreat (tick from which it may again), last_health (as of the last tick),
--   pilot (its hidden spidertron, once the remote is researched), and
--   route (list of positions, with `retreat` set on the way home) while the car is
--   flying on its own.
-- storage.effects: what artillery shots play now, a list of {object, start, frames, ticks}.
-- storage.lent_colors: player index -> {car, lent, own} while a player is in a car.

-- Which jet vehicle this is, in any of its versions, or nil if it is none.
local function kind_of(entity)
  if not (entity and entity.valid and entity.type == "car") then return end
  for name, kind in pairs(KINDS) do
    if entity.name == name or entity.name:sub(1, #name + 1) == name .. "-" then return kind end
  end
end

local function is_researched(force, technology)
  return force.technologies[technology].researched
end

local function has_gun(car, gun)
  return not (gun.weapon or gun.unlocked_by) or car.name:find("-" .. gun.key, 1, true) ~= nil
end

-- The gun in this weapon slot, if there is one.
local function gun_in(car, fit)
  for _, gun in pairs(kind_of(car).guns) do
    if gun.fit == fit and has_gun(car, gun) then return gun end
  end
end

-- All guns that were added to this car.
local function added_guns(car)
  local added = {}
  for _, gun in pairs(kind_of(car).guns) do
    if gun.weapon and has_gun(car, gun) then table.insert(added, gun) end
  end
  return added
end

-- A gun's place among the guns that this car has.
local function gun_index(car, gun)
  local index = 0
  for _, other in ipairs(kind_of(car).guns) do
    if has_gun(car, other) then index = index + 1 end
    if other == gun then return index end
  end
end

local function ammo_slot(car, gun)
  return car.get_inventory(defines.inventory.car_ammo)[gun_index(car, gun)]
end

-- The quality a car's gun works at: the car's, or its own if that is better.
local function gun_quality(mount, gun)
  local quality = mount.car.quality
  local own = gun.weapon and prototypes.quality[mount.weapon_qualities[gun.key] or "normal"]
  return own and own.level > quality.level and own or quality
end

-- What the hidden turret fires for this ammo, or nil if it must not.
local function round_for(gun, ammo)
  if gun.item and ammo ~= gun.item then return end
  local round = gun.round or gun.round_prefix and gun.round_prefix .. ammo or ammo
  return prototypes.item[round] and round
end

-- What does not fit in the inventory lands on the ground.
local function give(player, stack)
  local count = stack.count
  local given = player.insert(stack)
  if given < count then
    player.physical_surface.spill_item_stack{
      position = player.physical_position,
      stack = {name = stack.name, count = count - given, quality = stack.quality}
    }
  end
end

-- Where the car will be once it has moved this tick, which it does after this script ran.
-- What the script moves along goes there, or it would trail behind a fast car.
local function next_position(car)
  local angle, at = car.orientation * 2 * math.pi, car.position
  return {x = at.x + car.speed * math.sin(angle), y = at.y - car.speed * math.cos(angle)}
end

-- Turrets

local function magazine_slot(turret)
  return turret.get_inventory(defines.inventory.turret_ammo)[1]
end

local function rounds_in(stack)
  if not stack.valid_for_read then return 0 end
  return (stack.count - 1) * stack.prototype.magazine_size + stack.ammo
end

local function take_rounds(stack, amount)
  local left = rounds_in(stack) - amount
  if left <= 0 then
    stack.clear()
    return
  end
  local size = stack.prototype.magazine_size
  local count = math.ceil(left / size)
  stack.count = count
  stack.ammo = left - (count - 1) * size
end

local function remove_turrets(mount)
  for _, turret in pairs(mount.turrets) do
    if turret.valid then turret.destroy() end
  end
  mount.turrets = {}
  mount.rounds = {}
end

-- Whether the vehicle is down on the ground, not just stopped in the air.
local function is_parked(mount)
  return mount.height == 0 and math.abs(mount.car.speed) <= STOPPED
end

-- Whether the guns may fire by themselves now, by the two boxes the spidertron has too.
local function may_target(mount)
  local car = mount.car
  local gunner
  if car.driver_is_gunner then gunner = car.get_driver() else gunner = car.get_passenger() end
  if gunner then return mount.with_gunner end
  return mount.without_gunner
end

-- Keeps a gun's turret on the car, loaded with copies of the ammo in the car's slot. What
-- the turret fires is taken from the slot, so the slot always shows all the ammo there is.
-- A turret with no ammo would flash the game's warning, so without ammo there is none.
local function update_turret(mount, gun)
  local car, turret = mount.car, mount.turrets[gun.key]
  local slot = has_gun(car, gun) and ammo_slot(car, gun)
  if turret and turret.valid and slot then
    local fired = mount.rounds[gun.key] - rounds_in(magazine_slot(turret))
    if fired > 0 and slot.valid_for_read then take_rounds(slot, fired) end
    if fired > 0 and gun.parked then mount.artillery_leaves = game.tick + ARTILLERY_WARMUP + 1 end
  end
  -- Without its turret, a shell that was ordered would never leave.
  if gun.parked and turret and turret.valid and game.tick < (mount.artillery_leaves or 0) then
    mount.rounds[gun.key] = rounds_in(magazine_slot(turret))
    return turret
  end

  if not mount.auto[gun.key] or gun.parked and not is_parked(mount) or not may_target(mount)
    or not slot or not slot.valid_for_read or not round_for(gun, slot.name) or not is_researched(car.force, TARGETING_TECHNOLOGY) then
    if turret and turret.valid then turret.destroy() end
    mount.turrets[gun.key] = nil
    return
  end

  local quality = gun_quality(mount, gun)
  if turret and turret.valid and turret.quality.name ~= quality.name then turret.destroy() end
  if turret and turret.valid then
    -- Artillery starts aiming all over again whenever it is teleported, even to the same spot.
    local at, to = turret.position, next_position(car)
    if at.x ~= to.x or at.y ~= to.y then turret.teleport(to) end
  else
    turret = car.surface.create_entity{
      name = gun.turret, position = car.position, force = car.force, quality = quality
    }
    if not turret then return end
    turret.destructible = false
    if gun.parked then
      turret.relative_turret_orientation = (car.orientation + car.relative_turret_orientation) % 1
    end
    mount.turrets[gun.key] = turret
  end

  local loaded, name = magazine_slot(turret), round_for(gun, slot.name)
  local count = math.min(slot.count, MAGAZINES)
  if not loaded.valid_for_read or loaded.name ~= name or loaded.quality.name ~= slot.quality.name then
    loaded.set_stack{name = name, count = count, quality = slot.quality.name, ammo = slot.ammo}
  else
    if loaded.count ~= count then loaded.count = count end
    if loaded.ammo ~= slot.ammo then loaded.ammo = slot.ammo end
  end
  mount.rounds[gun.key] = rounds_in(loaded)
  return turret
end

-- Fills a slot from the car's trunk when it runs low. A slot that still has something in it
-- gets more of the same; an empty one takes the first stack that fits.
local function refill(car, slot, fits)
  local loaded = slot.valid_for_read
  if loaded and slot.count >= RELOAD_BELOW then return end
  local trunk = car.get_inventory(defines.inventory.car_trunk)
  for index = 1, #trunk do
    local stack = trunk[index]
    if stack.valid_for_read then
      local wanted
      if loaded then
        wanted = stack.name == slot.name and stack.quality.name == slot.quality.name
      else
        wanted = fits(stack)
      end
      if wanted then
        slot.transfer_stack(stack)
        return
      end
    end
  end
end

-- Reloads a gun, whoever is firing it.
local function reload(car, gun)
  if not has_gun(car, gun) then return end
  refill(car, ammo_slot(car, gun), function(stack)
    return stack.type == "ammo" and stack.prototype.ammo_category.name == gun.category
  end)
end

local function refuel(car)
  local fuel = car.burner.inventory
  refill(car, fuel[1], function(stack) return fuel.can_insert(stack) end)
end

-- Before 0.9.3 the turrets took magazines out of the car. Gives those back.
local function return_magazines(mount)
  local car = mount.car
  for _, gun in pairs(kind_of(car).guns) do
    local turret = mount.turrets[gun.key]
    local loaded = turret and turret.valid and magazine_slot(turret)
    if loaded and loaded.valid_for_read then
      local stack = {
        name = gun.item or loaded.name, count = loaded.count, quality = loaded.quality.name, ammo = loaded.ammo
      }
      stack.count = stack.count - car.insert(stack)
      if stack.count > 0 then car.surface.spill_item_stack{position = car.position, stack = stack} end
    end
  end
  remove_turrets(mount)
end

local function is_shooting(occupant)
  return occupant and occupant.shooting_state.state ~= defines.shooting.not_shooting
end

-- Stops whoever fires a gun by hand that needs the vehicle to be parked.
local function hold_fire(mount, tick)
  local car = mount.car
  for _, gun in ipairs(kind_of(car).guns) do
    if gun.parked and has_gun(car, gun) and not is_parked(mount) and car.selected_gun_index == gun_index(car, gun) then
      for _, occupant in pairs({car.get_driver() or false, car.get_passenger() or false}) do
        if occupant and is_shooting(occupant) then
          occupant.shooting_state = {
            state = defines.shooting.not_shooting, position = occupant.shooting_state.position
          }
          local player = occupant.object_name == "LuaPlayer" and occupant or occupant.player
          if player and tick >= (mount.next_hint or 0) then
            mount.next_hint = tick + HINT_TICKS
            player.create_local_flying_text{text = {"jet-car-gui.not-parked"}, position = car.position}
          end
        end
      end
    end
  end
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
  local shadow = kind_of(car).shadow
  return {entity = car, offset = {shadow.x * height, shadow.y * height}}
end

-- Goes by the fuel that is burning, which may differ from the one waiting in the slot.
local function choose_flame(mount)
  local burning = mount.car.burner.currently_burning
  local fuel = burning and burning.name.name or false
  if mount.fuel == fuel then return end
  mount.fuel = fuel
  local look = FLAMES[fuel]
  for index in pairs(kind_of(mount.car).nozzles) do
    local flame = mount[FLAME_PARTS[index]]
    flame.animation = "jet-car-flame-" .. (look or "default")
    flame.color = look and WHITE
      or fuel and prototypes.item[fuel].fuel_glow_color or DEFAULT_FLAME_COLOR
  end
end

local function draw_part(mount, part, animation, layer)
  if mount[part] and mount[part].valid then return end
  mount[part] = rendering.draw_animation{
    animation = animation,
    animation_speed = 0,
    render_layer = layer,
    target = mount.car,
    surface = mount.car.surface
  }
end

local function attach_pictures(mount)
  local kind = kind_of(mount.car)
  local name = kind.name
  if not (mount.shadow and mount.shadow.valid) then
    mount.height = mount.height or 1
    mount.shadow = rendering.draw_animation{
      animation = name .. "-shadow",
      animation_speed = 0,
      target = shadow_target(mount.car, mount.height),
      surface = mount.car.surface
    }
  end
  if kind.gun_shadow then
    draw_part(mount, "gun_shadow", kind.gun_shadow)
    mount.gun_shadow.target = shadow_target(mount.car, mount.height)
  end
  for _, part in ipairs({"gear", "gear_mask"}) do -- the mask goes on top
    draw_part(mount, part, name .. kind.parts[part] .. "0", kind.parts_layer)
  end
  if kind.siege then
    draw_part(mount, "walls", name .. "-walls-0", kind.parts_layer)
    mount.walls.visible = false
  end
  draw_part(mount, "rings", name .. "-rings", kind.parts_layer)
  for index in ipairs(kind.nozzles) do
    draw_part(mount, FLAME_PARTS[index], "jet-car-flame-default", PARTS_LAYER)
  end
  -- Before 0.9.9 the rings and the flame were one picture.
  if mount.glow and mount.glow.valid then mount.glow.destroy() end
  mount.glow = nil
  mount.gear_mask.color = mount.color
  -- What the parts show now, so that they are only changed when needed.
  mount.frames = {}
  mount.flying = nil
  mount.fuel = nil
  choose_flame(mount)
end

-- Each part is four animations, for a quarter of the directions each (see data.lua).
local function show_part(mount, part, direction, frames_per_direction, frame)
  local quarter = math.floor(direction / DIRECTIONS * 4)
  local offset = (direction - quarter * DIRECTIONS / 4) * frames_per_direction + frame
  local shown = quarter * 1000 + offset
  if mount.frames[part] == shown then return end
  mount.frames[part] = shown
  local kind = kind_of(mount.car)
  mount[part].animation = kind.name .. kind.parts[part] .. quarter
  mount[part].animation_offset = offset
end

-- True over ground a normal car could stand on: no water, cliffs or buildings.
local function can_land(car)
  return car.surface.can_place_entity{
    name = kind_of(car).ground,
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

-- Puts each flame on its nozzle of the hull's picture for this direction. It points away
-- from the car, and is shorter where the camera sees it more from the front or behind.
local function turn_flame(mount, direction)
  local angle = direction / DIRECTIONS * 2 * math.pi
  local x, y = -0.998 * math.sin(angle), 0.706 * math.cos(angle) + 0.05
  local kind = kind_of(mount.car)
  for index, nozzle in ipairs(kind.nozzles) do
    local flame = mount[FLAME_PARTS[index]]
    flame.orientation = math.atan2(x, -y) / (2 * math.pi) % 1
    flame.y_scale = math.sqrt(x * x + y * y)
    flame.target = {entity = mount.car, offset = {
      nozzle.x + nozzle.side * math.cos(angle) - nozzle.across * math.sin(angle) + x * FLAME_CENTER,
      nozzle.y + nozzle.side_down * math.sin(angle) + nozzle.down * math.cos(angle) + y * FLAME_CENTER
    }}
    -- Under the hull when the car heads down the screen, so that it hides the nozzle.
    flame.render_layer = math.cos(angle) < 0 and kind.flame_under or PARTS_LAYER
  end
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
    if mount.gun_shadow then mount.gun_shadow.target = shadow_target(car, mount.height) end
  end

  local direction = picture_direction(car.orientation)
  local step = math.floor((1 - mount.height) * (GEAR_STEPS - 1) + 0.5)
  if mount.frames.shadow ~= direction then
    mount.frames.shadow = direction
    shadow.animation_offset = direction
  end
  if mount.gun_shadow then
    local gun_direction = picture_direction(car.orientation + car.relative_turret_orientation)
    if mount.frames.gun_shadow ~= gun_direction then
      mount.frames.gun_shadow = gun_direction
      mount.gun_shadow.animation_offset = gun_direction
    end
  end
  show_part(mount, "gear", direction, GEAR_STEPS, step)
  show_part(mount, "gear_mask", direction, GEAR_STEPS, step)
  -- The rings are drawn to fit the folded wheels.
  local flying = step == 0
  local nozzles = kind_of(car).nozzles
  if mount.flying ~= flying then
    mount.flying = flying
    mount.rings.visible = flying
    for index in ipairs(nozzles) do mount[FLAME_PARTS[index]].visible = flying end
  end
  if flying then
    if mount.frames.flame ~= direction then
      mount.frames.flame = direction
      mount.rings.animation_offset = direction
      turn_flame(mount, direction)
    end
    local frame = math.floor(tick / FLAME_TICKS) % FLAME_FRAMES
    for index in ipairs(nozzles) do mount[FLAME_PARTS[index]].animation_offset = frame end
  end
end

-- Artillery

-- The gun that only fires when parked, if this car has one.
local function parked_gun(car)
  for _, gun in ipairs(kind_of(car).guns) do
    if gun.parked and has_gun(car, gun) then return gun end
  end
end

local function gun_direction(car)
  return picture_direction(car.orientation + car.relative_turret_orientation)
end

local function remove_gun(mount)
  for _, part in pairs({"gun", "shadow"}) do
    if mount.risen[part] and mount.risen[part].valid then mount.risen[part].destroy() end
    mount.risen[part] = nil
  end
end

local function shells_in(car)
  local count = 0
  for _, inventory in pairs({defines.inventory.car_ammo, defines.inventory.car_trunk}) do
    for _, stack in pairs(car.get_inventory(inventory).get_contents()) do
      local category = prototypes.item[stack.name].ammo_category
      if category and category.name == "artillery-shell" then count = count + stack.count end
    end
  end
  return count
end

-- Whether someone in the car is firing this gun by hand.
local function fires_by_hand(car, gun)
  return car.selected_gun_index == gun_index(car, gun)
    and (is_shooting(car.get_driver()) or is_shooting(car.get_passenger()))
end

-- Whether the hidden turret is turning toward a target. Until it does, it is kept pointing
-- the same way as the visible one, so that they start out together.
local function is_aiming(mount, gun)
  local car, turret, risen = mount.car, mount.turrets[gun.key], mount.risen
  if not (turret and turret.valid) then
    risen.aim = nil
    return false
  end
  local aim = turret.relative_turret_orientation
  local turning = risen.aim ~= nil and aim ~= risen.aim
  risen.aim = aim
  if not turning and game.tick >= risen.needed + GUN_STAYS then
    local visible = (car.orientation + car.relative_turret_orientation) % 1
    if math.abs(visible - aim) > 0.001 then
      turret.relative_turret_orientation = visible
      risen.aim = turret.relative_turret_orientation
    end
  end
  return turning
end

-- Raises the gun when it is needed, folds it away some time after or when the car takes off,
-- and draws it.
local function raise_gun(mount, gun, tick)
  local car = mount.car
  mount.risen = mount.risen or {up = 0, needed = -GUN_STAYS, shot = -RECOIL_TICKS}
  local risen = mount.risen
  local parked = gun and is_parked(mount)
  if parked and ammo_slot(car, gun).valid_for_read and fires_by_hand(car, gun) or gun and is_aiming(mount, gun)
    or tick < (mount.artillery_leaves or 0) then
    risen.needed = tick
  end

  -- A shell that was ordered by hand is gone from the car, but leaves the gun a bit later.
  if tick < risen.needed + GUN_STAYS and gun then
    local shells = shells_in(car)
    if parked and shells < (risen.shells or 0) then
      mount.artillery_leaves = math.max(mount.artillery_leaves or 0, tick + ARTILLERY_WARMUP + 1)
    end
    risen.shells = shells
  else
    risen.shells = nil
  end
  -- The game would still fire at the last click once the turret has turned there. Changing
  -- guns makes it forget that.
  if gun and risen.parked and not parked then
    local index = gun_index(car, gun)
    if car.selected_gun_index == index then
      car.selected_gun_index = 1
      risen.reselect = index
    end
  elseif gun and risen.reselect then
    if car.selected_gun_index == 1 then car.selected_gun_index = risen.reselect end
    risen.reselect = nil
  end
  risen.parked = parked

  local since_shot = tick - risen.shot
  local stay = since_shot < RECOIL_TICKS or tick < (mount.artillery_leaves or 0)
    or parked and tick < risen.needed + GUN_STAYS
  if stay then
    risen.up = math.min(1, risen.up + 1 / ARTILLERY_WARMUP)
  else
    risen.up = math.max(0, risen.up - 1 / ARTILLERY_WARMUP)
  end
  if risen.up == 0 then
    remove_gun(mount)
    return
  end

  local step = math.floor(risen.up * GUN_READY + 0.5)
  for _, part in ipairs(RECOIL) do
    if since_shot < 0 or since_shot >= RECOIL_TICKS then break end
    step = part.step
    since_shot = since_shot - part.ticks
    if since_shot < 0 then break end
  end
  local direction = gun_direction(car)
  local quarter = math.floor(direction / DIRECTIONS * 4)
  for part, name in pairs({gun = "jet-tank-gun-", shadow = "jet-tank-artillery-shadow-"}) do
    if not (risen[part] and risen[part].valid) then
      risen[part] = rendering.draw_animation{
        animation = name .. quarter,
        animation_speed = 0,
        render_layer = part == "gun" and PARTS_LAYER or nil,
        target = car,
        surface = car.surface
      }
    end
    risen[part].animation = name .. quarter
    risen[part].animation_offset = direction % (DIRECTIONS / 4) * GUN_STEPS + step
  end
end

-- Turns the visible turret with the hidden artillery turret while that is at work.
local function turn_to_artillery(mount, tick)
  local car, turret = mount.car, mount.turrets.artillery
  if not (turret and turret.valid) or tick >= mount.risen.needed + GUN_STAYS then return false end
  if is_shooting(car.get_driver()) or is_shooting(car.get_passenger()) then return false end
  car.relative_turret_orientation = (turret.relative_turret_orientation - car.orientation) % 1
  return true
end

local function play_effects(tick)
  for index = #storage.effects, 1, -1 do
    local effect = storage.effects[index]
    local frame = math.floor((tick - effect.start) / effect.ticks)
    if not effect.object.valid then
      table.remove(storage.effects, index)
    elseif frame >= effect.frames then
      effect.object.destroy()
      table.remove(storage.effects, index)
    else
      effect.object.animation_offset = frame
    end
  end
end

local function show_shot(mount)
  local car, tick = mount.car, game.tick
  mount.risen = mount.risen or {up = 0, needed = tick}
  mount.risen.up = 1
  mount.risen.shot = tick
  mount.risen.needed = tick

  local angle = gun_direction(car) / DIRECTIONS * 2 * math.pi
  -- The barrel as the camera sees it, from its foot to the muzzle.
  local barrel = {x = 0.899 * math.sin(angle), y = -0.310 - 0.635 * math.cos(angle)}
  local length = math.sqrt(barrel.x ^ 2 + barrel.y ^ 2)
  local muzzle = {
    x = car.position.x + MUZZLE.x + MUZZLE.across * math.sin(angle),
    y = car.position.y + MUZZLE.y - MUZZLE.down * math.cos(angle)
  }
  for _, effect in ipairs(SHOT_EFFECTS) do
    local target, orientation = {x = car.position.x, y = car.position.y + 0.19}, 0
    if effect.back then
      local ahead = effect.center / length - effect.back
      target = {x = muzzle.x + barrel.x * ahead, y = muzzle.y + barrel.y * ahead}
      orientation = math.atan2(barrel.x, -barrel.y) / (2 * math.pi) % 1
    end
    table.insert(storage.effects, {
      object = rendering.draw_animation{
        animation = effect.animation,
        animation_speed = 0,
        render_layer = effect.layer,
        orientation = orientation,
        target = target,
        surface = car.surface
      },
      start = tick,
      frames = effect.frames,
      ticks = effect.ticks
    })
  end
  rendering.draw_light{
    sprite = "utility/light_medium",
    scale = 1.5,
    intensity = 0.8,
    color = {r = 1, g = 0.7, b = 0.35},
    target = muzzle,
    surface = car.surface,
    time_to_live = 10
  }
  car.surface.play_sound{path = "jet-tank-artillery", position = car.position}
end

-- Every artillery shot in the game comes by here (see data-final-fixes.lua).
script.on_event(defines.events.on_script_trigger_effect, function(event)
  local source = event.source_entity
  if event.effect_id ~= "jet-tank-artillery" or not (source and source.valid) then return end
  local fired = kind_of(source) and storage.mounts[source.unit_number]
  if source.name == "jet-tank-artillery-turret" then
    for _, mount in pairs(storage.mounts) do
      if mount.turrets.artillery == source and mount.car.valid then fired = mount end
    end
  end
  if not fired then return end
  -- The tank has a flash of its own.
  for _, flash in pairs(source.surface.find_entities_filtered{
    name = "artillery-cannon-muzzle-flash", position = event.source_position, radius = 1
  }) do
    flash.destroy()
  end
  show_shot(fired)
end)

-- Engine

-- How many levels of a research are done.
local function levels(force, name)
  local technology = force.technologies[name]
  -- The level is the one to research next, starting at 1, until the last one is done.
  return technology.level - (technology.researched and 0 or 1)
end

local function tuning_bonus(force)
  return SPEED_PER_TUNING * levels(force, TUNING_TECHNOLOGY)
end

local function braking_bonus(force)
  return BRAKES_PER_LEVEL * levels(force, BRAKING_TECHNOLOGY)
end

-- The share of acid damage that the research stops, which never gets to all of it.
local function acid_bonus(force)
  return 1 - (1 - ACID_PER_LEVEL) ^ levels(force, ACID_TECHNOLOGY)
end

-- A vehicle's brakes are fixed in its prototype, so this slows it down further, in
-- proportion to what the game's own brakes did in the last tick.
local function brake(mount)
  local car = mount.car
  local speed, before = car.speed, mount.speed or 0
  local acceleration, pressed = defines.riding.acceleration, car.riding_state.acceleration
  local braking = pressed == acceleration.braking
    or pressed == acceleration.reversing and speed > 0
    or pressed == acceleration.accelerating and speed < 0
  local lost = math.abs(before) - math.abs(speed)
  if braking and lost > 0 and before * speed > 0 then
    local left = math.max(0, math.abs(speed) - lost * braking_bonus(car.force))
    speed = speed > 0 and left or -left
    car.speed = speed
  end
  mount.speed = speed
end

-- Top speed compared to a normal quality car without engine tuning.
local function speed_factor(car)
  return 1 + SPEED_PER_LEVEL * car.quality.level + tuning_bonus(car.force)
end

local function set_speed(car)
  -- Top speed follows the square root of engine power, hence the square.
  car.effectivity_modifier = speed_factor(car) ^ 2
end

-- Someone took this car's reactor out this tick, so it is in the trunk or on a player.
local function remove_loose_reactors(car)
  local reactor = {name = FUSION_REACTOR, count = 1}
  car.get_inventory(defines.inventory.car_trunk).remove(reactor)
  for _, player in pairs(game.connected_players) do
    local cursor = player.cursor_stack
    if cursor and cursor.valid_for_read and cursor.name == FUSION_REACTOR then cursor.clear() end
    player.remove_item(reactor)
  end
end

-- The reactor sits in the fuel slot and never runs out. Fuel put in its place burns first,
-- and the reactor is back as soon as the slot is empty.
local function run_on_fusion(mount)
  local car = mount.car
  local burner = car.burner
  local slot = burner.inventory[1]
  local fuel = slot.valid_for_read and slot.name ~= FUSION_REACTOR
  if mount.reactor == nil then
    -- Fuel from before the research makes way.
    if fuel then
      local stack = {name = slot.name, count = slot.count, quality = slot.quality.name}
      stack.count = stack.count - car.get_inventory(defines.inventory.car_trunk).insert(stack)
      if stack.count > 0 then
        car.surface.spill_item_stack{position = car.position, stack = stack}
      end
      slot.clear()
      fuel = false
    end
    burner.currently_burning = nil
  end
  if mount.reactor and (fuel or not slot.valid_for_read) then remove_loose_reactors(car) end
  if not slot.valid_for_read then slot.set_stack{name = FUSION_REACTOR, count = 1} end
  mount.reactor = not fuel

  local burning = burner.currently_burning
  local on_reactor = burning and burning.name.name == FUSION_REACTOR
  if fuel and on_reactor then
    -- Start on the fuel now, not once the reactor's energy is used up.
    burner.currently_burning = {name = slot.name, quality = slot.quality.name}
    burner.remaining_burning_fuel = prototypes.item[slot.name].fuel_value
    if slot.count > 1 then slot.count = slot.count - 1 else slot.clear() end
  elseif not fuel and (on_reactor or not burning or burner.remaining_burning_fuel <= 0) then
    if not on_reactor then burner.currently_burning = FUSION_REACTOR end
    burner.remaining_burning_fuel = prototypes.item[FUSION_REACTOR].fuel_value
  end
end

-- Gives the grid the power a portable fusion reactor of the car's quality would. Batteries
-- share it out by the game's own rules. Without any, each piece gets its share directly, no
-- faster than it can take it in.
local function power_grid(car)
  local batteries, others = {}, {}
  for _, equipment in pairs(car.grid.equipment) do
    local need = equipment.type ~= "equipment-ghost" and equipment.max_energy - equipment.energy or 0
    if equipment.type == "battery-equipment" then
      table.insert(batteries, {equipment = equipment, need = need})
    elseif need > 0 and equipment.prototype.energy_production == 0 then
      local limit = equipment.prototype.energy_source.get_input_flow_limit(equipment.quality)
      table.insert(others, {equipment = equipment, need = math.min(need, limit * GRID_TICKS)})
    end
  end

  local takers = batteries[1] and batteries or others
  -- What the small ones leave of their share goes to the bigger ones.
  table.sort(takers, function(a, b) return a.need < b.need end)
  local energy = prototypes.equipment[GRID_REACTOR].energy_production * car.quality.default_multiplier * GRID_TICKS
  for index, taker in ipairs(takers) do
    local given = math.min(taker.need, energy / (#takers - index + 1))
    if given > 0 then taker.equipment.energy = taker.equipment.energy + given end
    energy = energy - given
  end
end

-- Siege mode

local function in_siege_mode(mount)
  return mount.siege == 1
end

-- Gives each shield as much again as it gained by itself since the last time.
local function boost_shields(mount)
  local grid = mount.car.grid
  if grid.max_shield == 0 then return end
  local before, now = mount.shields or {}, {}
  for _, equipment in pairs(grid.equipment) do
    if equipment.type == "energy-shield-equipment" then
      local id = equipment.position.x + 100 * equipment.position.y
      local gained = before[id] and equipment.shield - before[id] or 0
      if gained > 0 then
        equipment.shield = math.min(equipment.max_shield, equipment.shield + gained * SIEGE_SHIELDS)
      end
      now[id] = equipment.shield
    end
  end
  mount.shields = now
end

-- The nth chunk of a square spiral around the middle, from 0.
local function spiral(n)
  if n == 0 then return 0, 0 end
  local ring = math.ceil((math.sqrt(n + 1) - 1) / 2)
  local side = 2 * ring
  local along = n - (side - 1) ^ 2
  local edge, step = math.floor(along / side), along % side
  if edge == 0 then return ring, step - ring end
  if edge == 1 then return ring - step, ring end
  if edge == 2 then return -ring, ring - step end
  return step - ring, -ring
end

-- Explores the next chunk in the range of the artillery gun, from the inside out. When it is
-- done it starts over, which keeps the map up to date.
local function scout(mount, gun)
  local car = mount.car
  local x, y = math.floor(car.position.x / 32), math.floor(car.position.y / 32)
  local center = mount.scout_center
  if not center or center.x ~= x or center.y ~= y or center.surface ~= car.surface.index then
    mount.scout_center = {x = x, y = y, surface = car.surface.index}
    mount.scouted = 0
  end
  local range = prototypes.item[gun.gun].attack_parameters.range
    * (1 + car.force.artillery_range_modifier) * gun_quality(mount, gun).range_multiplier
  local radius = math.ceil(range / 32)
  local dx, dy
  repeat -- skip the corners of the square
    dx, dy = spiral(mount.scouted)
    mount.scouted = mount.scouted + 1
  until dx * dx + dy * dy <= radius * radius
  if mount.scouted >= (2 * radius + 1) ^ 2 then mount.scouted = 0 end
  local left, top = (x + dx) * 32, (y + dy) * 32
  if not car.surface.is_chunk_generated{x + dx, y + dy} then
    car.surface.request_to_generate_chunks({left + 16, top + 16}, 0)
  end
  car.force.chart(car.surface, {{left, top}, {left + 31, top + 31}})
end

local function show_walls(mount)
  local step = math.ceil(mount.siege * WALL_STEPS - 0.001) - 1 -- never mind rounding errors
  local direction = picture_direction(mount.car.orientation)
  local shown = step >= 0 and direction * WALL_STEPS + step
  if mount.frames.walls == shown then return end
  mount.frames.walls = shown
  mount.walls.visible = step >= 0
  if step < 0 then return end
  -- Each half of the directions is an animation of its own (see data.lua).
  local half = DIRECTIONS / 2
  mount.walls.animation = kind_of(mount.car).name .. "-walls-" .. math.floor(direction / half)
  mount.walls.animation_offset = direction % half * WALL_STEPS + step
end

local function run_siege_mode(mount, tick)
  if not is_parked(mount) then
    mount.siege = math.max(0, (mount.siege or 0) - 1 / UNSIEGE_TICKS)
    mount.shields = nil
    show_walls(mount)
    return
  end
  mount.siege = math.min(1, (mount.siege or 0) + 1 / SIEGE_TICKS)
  show_walls(mount)
  if not in_siege_mode(mount) then return end
  local id = mount.car.unit_number
  if (tick + id) % GRID_TICKS == 0 then boost_shields(mount) end
  if (tick + id) % SCOUT_TICKS == 0 then
    local gun = parked_gun(mount.car)
    if gun then scout(mount, gun) end
  end
end

-- Add-ons

local function charge_in_storm(mount)
  local car = mount.car
  local surface = car.surface
  if not surface.planet or surface.planet.name ~= STORM_PLANET then return end
  -- Lightning strikes from sunset to sunrise.
  if surface.daytime < surface.dusk or surface.daytime > surface.dawn then return end
  if not is_researched(car.force, STORM_TECHNOLOGY) or math.random() >= STORM_CHANCE then return end
  local charged = false
  for _, equipment in pairs(car.grid.equipment) do
    if equipment.type == "battery-equipment" and equipment.energy < equipment.max_energy then
      equipment.energy = math.min(equipment.max_energy, equipment.energy + STORM_CHARGE * equipment.max_energy)
      charged = true
    end
  end
  if charged then surface.create_entity{name = "spark-explosion-higher", position = car.position} end
end

script.on_event(defines.events.on_entity_damaged, function(event)
  local car = event.entity
  local mount = kind_of(car) and storage.mounts[car.unit_number]
  if not mount then return end
  local taken = 1 -- share of the damage that still counts
  if event.damage_type.name == "physical" and is_researched(car.force, PLATING_TECHNOLOGY) then
    taken = 1 - PLATING
  elseif event.damage_type.name == "acid" and kind_of(car).acid_research then
    taken = 1 - acid_bonus(car.force)
  end
  if in_siege_mode(mount) then taken = taken * (1 - SIEGE_HARDENING) end
  local before = mount.health or event.final_health
  if taken < 1 then
    -- Shields may have taken some of the damage, so go by the health that was lost.
    local lost = event.final_health > 0 and before - event.final_health or event.final_damage_amount
    lost = math.min(lost, event.final_damage_amount)
    local health = (event.final_health > 0 and event.final_health + lost or before) - lost * taken
    if lost > 0 and health > event.final_health then car.health = health end
  end
  mount.health = car.health
end, {{filter = "type", type = "car"}})

-- Colour

-- A car that never had a colour reports a fully transparent black.
local function painted(color)
  return color and (color.r > 0 or color.g > 0 or color.b > 0 or color.a > 0) and color
end

local function same_color(a, b)
  return math.abs(a.r - b.r) < 0.01 and math.abs(a.g - b.g) < 0.01 and math.abs(a.b - b.b) < 0.01
end

local function lend_color(player)
  local car = player.physical_vehicle
  local mount = kind_of(car) and storage.mounts[car.unit_number]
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

-- Whether the driver is pressing a key to drive, which ends the trip.
local function is_steered(car)
  if not car.get_driver() then return false end
  local riding, state = defines.riding, car.riding_state
  return state.acceleration ~= riding.acceleration.nothing or state.direction ~= riding.direction.straight
end

local function follow_route(mount)
  local car, route = mount.car, mount.route
  if is_steered(car) or route.retreat and not is_empty(car) then
    mount.route = nil
    return
  end

  local dx, dy = route[1].x - car.position.x, route[1].y - car.position.y
  local distance = math.sqrt(dx * dx + dy * dy)
  if distance <= (route[2] and CALL_PASS_DISTANCE or CALL_STOP_DISTANCE) then
    table.remove(route, 1)
    if mount.pilot and mount.pilot.valid and not route.retreat then
      mount.pilot.autopilot_destination = nil
      for _, position in pairs(route) do mount.pilot.add_autopilot_destination(position) end
    end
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

  local speed = math.min(kind_of(car).call_speed * speed_factor(car), distance * 0.05)
  if math.abs(turn) > 0.1 then speed = math.min(speed, 0.1) end -- turn first, then go
  car.speed = math.min(speed, math.max(car.speed, 0) + CALL_ACCELERATION)
end

-- Where a car retreats to: the home set in its window, or else its planet's spawn point.
local function retreat_spot(mount)
  local car, home = mount.car, mount.home
  if home and home.surface == car.surface.index then return home end
  return car.force.get_spawn_position(car.surface)
end

-- Sends an empty car home when a hit leaves it badly damaged. It does so once, so that
-- the remote can send it elsewhere after that.
local function check_retreat(mount)
  local car = mount.car
  if mount.retreating and not (mount.route and mount.route.retreat) then
    -- It arrived, or someone took over.
    mount.retreating = nil
    mount.next_retreat = game.tick + RETREAT_COOLDOWN
  end

  local before = mount.last_health or car.health
  mount.last_health = car.health
  if car.health >= RETREAT_BELOW * car.max_health then
    mount.retreated = nil
    return
  end
  if car.health >= before or mount.retreated or not mount.retreat
    or game.tick < (mount.next_retreat or 0)
    or not is_empty(car) or not is_researched(car.force, RETREAT_TECHNOLOGY) then
    return
  end
  local spot = retreat_spot(mount)
  local dx, dy = spot.x - car.position.x, spot.y - car.position.y
  if dx * dx + dy * dy < RETREAT_DISTANCE ^ 2 then return end
  mount.retreated = true
  mount.retreating = true
  mount.route = {{x = spot.x, y = spot.y}, retreat = true}
  if mount.pilot and mount.pilot.valid then
    mount.pilot.follow_target = nil
    mount.pilot.autopilot_destination = nil
  end
  car.force.add_custom_alert(car, {type = "item", name = kind_of(car).name}, {"jet-car-gui.retreating"}, true)
end

-- Gives the pilot the car's place and colour, and makes one if there is none.
local function set_up_pilot(mount)
  local car, pilot = mount.car, mount.pilot
  if pilot and pilot.valid and pilot.surface ~= car.surface then pilot.destroy() end
  if not (pilot and pilot.valid) then
    if not is_researched(car.force, REMOTE_TECHNOLOGY) then return end
    pilot = car.surface.create_entity{name = kind_of(car).pilot, position = car.position, force = car.force}
    if not pilot then return end
    pilot.destructible = false
    pilot.operable = false
    mount.pilot = pilot
  end
  pilot.color = mount.color
end

local function remove_pilot(mount)
  if mount.pilot and mount.pilot.valid then mount.pilot.destroy() end
  mount.pilot = nil
end

-- Keeps the pilot on the car, and makes its destinations the car's route.
local function follow_pilot(mount)
  local car, pilot = mount.car, mount.pilot
  if not (pilot and pilot.valid) then return end
  local at, to = pilot.position, next_position(car)
  if at.x ~= to.x or at.y ~= to.y then pilot.teleport(to) end

  local target = pilot.follow_target
  local route = pilot.autopilot_destinations
  if not target and not route[1] then
    -- The game drops the last destination a little before the car is there.
    if mount.route and mount.route[2] then mount.route = {mount.route[#mount.route]} end
  elseif is_steered(car) then
    pilot.follow_target = nil
    pilot.autopilot_destination = nil
  elseif not target then
    mount.route = route
  elseif target.valid and target.surface == car.surface then
    local dx, dy = target.position.x - to.x, target.position.y - to.y
    local far = dx * dx + dy * dy > FOLLOW_DISTANCE ^ 2
    mount.route = far and {{x = target.position.x, y = target.position.y}} or nil
    if not far then car.speed = 0 end
  end
end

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
  mount.auto = mount.auto or {}
  for _, gun in pairs(kind_of(car).guns) do
    if mount.auto[gun.key] == nil then mount.auto[gun.key] = gun.auto end
  end
  if mount.retreat == nil then mount.retreat = true end
  if mount.with_gunner == nil then mount.with_gunner = true end
  if mount.without_gunner == nil then mount.without_gunner = true end
  mount.turrets = mount.turrets or {}
  mount.weapon_qualities = mount.weapon_qualities or {}
  if not mount.rounds then return_magazines(mount) end
  -- The game stores a car's colour in its item, so a car placed again keeps it.
  mount.color = painted(mount.color) or painted(car.color)
    or car.last_user and painted(car.last_user.color) or DEFAULT_COLOR
  car.color = mount.color
  -- A car from before it had logistics only joins the network once it moves. This counts.
  car.teleport(car.position)
  set_speed(car)
  attach_pictures(mount)
end

-- Swapping cars

-- The version of this car that carries these guns (a list, in the order of its kind's guns),
-- with a trunk that fits its quality. A jet car's also has the badge and range of a gun with
-- a quality of its own (see data.lua).
local function version_with(car, guns, weapon_qualities)
  local name = kind_of(car).version
  for _, gun in ipairs(guns) do name = name .. "-" .. gun.key end
  local bigger = name .. "-" .. car.quality.name
  if prototypes.entity[bigger] then name = bigger end
  local quality = #guns == 1 and weapon_qualities[guns[1].key] or "normal"
  local with_quality = name .. "-with-" .. quality
  return prototypes.entity[with_quality] and with_quality or name
end

-- Copies a car's logistic requests and settings to another one.
local function copy_logistics(from, to)
  local old = from.get_logistic_point(defines.logistic_member_index.car_requester)
  local new = to.get_logistic_point(defines.logistic_member_index.car_requester)
  if not old or not new then return end
  new.enabled = old.enabled
  new.trash_not_requested = old.trash_not_requested
  to.request_from_buffers = from.request_from_buffers
  for index = new.sections_count, 1, -1 do new.remove_section(index) end
  for _, section in pairs(old.sections) do
    -- A group brings its own requests.
    local copy = section.is_manual and new.add_section(section.group)
    if copy then
      for slot = 1, section.group == "" and section.filters_count or 0 do
        local filter = section.get_slot(slot)
        if filter.value then copy.set_slot(slot, filter) end
      end
      copy.active = section.active
      copy.multiplier = section.multiplier
    end
  end
end

-- Moves what is left in a trunk to the other one, and what doesn't fit there to chests next
-- to the car, or to the ground if there is no room for a chest.
local function move_overflow(from, to)
  local old, new = from.get_inventory(defines.inventory.car_trunk), to.get_inventory(defines.inventory.car_trunk)
  local chest
  for slot = #new + 1, #old do
    local stack = old[slot]
    if stack.valid_for_read then
      local empty = new.find_empty_stack{name = stack.name, quality = stack.quality.name}
      if empty then
        empty.swap_stack(stack)
      else
        empty = chest and chest.get_inventory(defines.inventory.chest).find_empty_stack()
        if not empty then
          local position = to.surface.find_non_colliding_position(CHEST, to.position, 20, 1, true)
          chest = position and to.surface.create_entity{name = CHEST, position = position, force = to.force}
          empty = chest and chest.get_inventory(defines.inventory.chest).find_empty_stack()
        end
        if empty then
          empty.swap_stack(stack)
        else
          to.surface.spill_item_stack{position = to.position, stack = stack}
        end
      end
    end
  end
end

local function move_contents(from, to)
  for _, inventory in pairs{
    defines.inventory.car_trunk, defines.inventory.car_trash
  } do
    local old, new = from.get_inventory(inventory), to.get_inventory(inventory)
    for slot = 1, math.min(#old, #new) do
      if inventory == defines.inventory.car_trunk then
        local filter = old.get_filter(slot)
        if filter then new.set_filter(slot, filter) end
      end
      if old[slot].valid_for_read then new[slot].swap_stack(old[slot]) end
    end
  end

  move_overflow(from, to)

  -- Ammo goes with its gun, which may have moved to another slot. use_weapon_slot has
  -- already taken out what belongs to a gun that is leaving.
  for _, gun in pairs(kind_of(from).guns) do
    local old = has_gun(from, gun) and ammo_slot(from, gun)
    if old and old.valid_for_read then
      if has_gun(to, gun) then
        ammo_slot(to, gun).swap_stack(old)
      else -- its research was undone
        to.get_inventory(defines.inventory.car_trunk).insert(old)
      end
    end
  end

  copy_logistics(from, to)

  local fuel, new_fuel = from.burner.inventory, to.burner.inventory
  for slot = 1, #fuel do
    if fuel[slot].valid_for_read then new_fuel[slot].swap_stack(fuel[slot]) end
  end
  local burning = from.burner.currently_burning
  if burning then
    to.burner.currently_burning = {name = burning.name.name, quality = burning.quality.name}
    to.burner.remaining_burning_fuel = from.burner.remaining_burning_fuel
  end

  for _, equipment in pairs(from.grid.equipment) do
    local ghost = equipment.type == "equipment-ghost" -- planned, waiting for robots
    local copy = to.grid.put{
      name = ghost and equipment.ghost_name or equipment.name,
      quality = equipment.quality,
      position = equipment.position,
      ghost = ghost
    }
    if copy and not ghost then
      if equipment.energy > 0 then copy.energy = equipment.energy end
      if equipment.shield > 0 then copy.shield = equipment.shield end
    end
  end
end

-- Puts another jet car in this one's place, with everything in it, and returns it.
local function swap(car, name)
  if car.name == name then return car end
  local new = car.surface.create_entity{
    name = name, position = car.position, force = car.force, quality = car.quality
  }
  if not new then return car end
  local id = car.unit_number
  new.orientation = car.orientation
  new.speed = car.speed
  new.health = car.health
  new.last_user = car.last_user
  if car.color then new.color = car.color end
  new.driver_is_gunner = car.driver_is_gunner
  local selected = car.selected_gun_index
  new.relative_turret_orientation = car.relative_turret_orientation
  move_contents(car, new)

  local mount = storage.mounts[id]
  if mount then
    storage.mounts[id] = nil
    storage.mounts[new.unit_number] = mount
    mount.car = new
    if mount.risen then remove_gun(mount) end
    -- The pictures follow the old car, so draw new ones.
    for _, part in pairs{"shadow", "gun_shadow", "gear", "gear_mask", "walls", "rings", "flame", "flame_2"} do
      if mount[part] and mount[part].valid then mount[part].destroy() end
      mount[part] = nil
    end
    set_up(new)
  end

  -- Keep the same gun selected, if it is still there.
  if selected then
    local index = 0
    for _, gun in pairs(kind_of(new).guns) do
      if has_gun(car, gun) then selected = selected - 1 end
      if has_gun(new, gun) then
        index = index + 1
        if selected == 0 and has_gun(car, gun) then new.selected_gun_index = index end
      end
    end
  end

  local driver, passenger = car.get_driver(), car.get_passenger()
  if driver then
    car.set_driver(nil)
    new.set_driver(driver)
  end
  if passenger then
    car.set_passenger(nil)
    new.set_passenger(passenger)
  end
  local viewers = {}
  for _, player in pairs(game.connected_players) do
    if player.opened == car then table.insert(viewers, player) end
  end
  car.destroy()
  for _, player in pairs(viewers) do player.opened = new end
  return new
end

-- A click on a weapon slot: puts the gun in the player's hand into the car, or takes out the
-- one in that slot. A gun goes in the slot it belongs in, whichever was clicked. If there is
-- one already, they trade places.
local function use_weapon_slot(player, mount, fit)
  local car, cursor = mount.car, player.cursor_stack
  if not cursor then return end
  local new
  if cursor.valid_for_read then
    for _, gun in pairs(kind_of(car).guns) do
      if gun.weapon == cursor.name then new = gun end
    end
    local problem = not new and "jet-car-gui.does-not-fit-" .. kind_of(car).name
      or new.technology and not is_researched(car.force, new.technology) and "jet-car-gui.not-researched"
    if problem then
      player.create_local_flying_text{text = {problem}, create_at_cursor = true}
      return
    end
    fit = new.fit
  end
  local old = gun_in(car, fit)
  if not old and not new then return end

  -- The old gun's ammo does not fit the new one, so it goes back to the player.
  if old and old ~= new then
    local ammo = ammo_slot(car, old)
    if ammo.valid_for_read then
      give(player, ammo)
      ammo.clear()
    end
  end
  local guns = {}
  for _, gun in pairs(kind_of(car).guns) do
    if gun == new or gun ~= old and has_gun(car, gun) and (gun.weapon or gun.unlocked_by) then
      table.insert(guns, gun)
    end
  end
  local qualities = mount.weapon_qualities
  local old_quality = old and qualities[old.key]
  if old then qualities[old.key] = nil end
  if new then qualities[new.key] = cursor.quality.name end
  local swapped = swap(car, version_with(car, guns, qualities))
  if gun_in(swapped, fit) ~= new then
    if new then qualities[new.key] = nil end
    if old then qualities[old.key] = old_quality end
    return
  end

  local taken = old and {name = old.weapon, count = 1, quality = old_quality or "normal"}
  if new then cursor.count = cursor.count - 1 end
  if taken then
    if cursor.valid_for_read then give(player, taken) else cursor.set_stack(taken) end
  end
  if swapped == car then player.opened = car end -- same kind of gun: only redraw the panel
end

-- The guns that this car's version should have: `added` ones, and those that research puts on
-- every vehicle of its kind.
local function version_guns(car, added)
  local wanted, guns = {}, {}
  for _, gun in pairs(added) do wanted[gun] = true end
  for _, gun in ipairs(kind_of(car).guns) do
    if wanted[gun] or gun.unlocked_by and is_researched(car.force, gun.unlocked_by) then table.insert(guns, gun) end
  end
  return guns
end

local function set_up_version(car)
  local mount = storage.mounts[car.unit_number]
  local guns = added_guns(car)
  if mount and mount.weapon_quality then
    -- Before 0.10.0 there was only one weapon slot.
    mount.weapon_qualities = guns[1] and {[guns[1].key] = mount.weapon_quality}
    mount.weapon_quality = nil
  end
  set_up(swap(car, version_with(car, version_guns(car, guns), mount and mount.weapon_qualities or {})))
end

local function set_up_all()
  storage.mounts = storage.mounts or {}
  -- Before 0.9.12 the script drew circles around the selected cars.
  for _, circles in pairs(storage.selections or {}) do
    for _, circle in pairs(circles) do
      if circle.valid then circle.destroy() end
    end
  end
  storage.selections = nil
  storage.lent_colors = storage.lent_colors or {}
  storage.effects = storage.effects or {}
  for _, surface in pairs(game.surfaces) do
    for _, car in pairs(surface.find_entities_filtered{type = "car"}) do
      if kind_of(car) then set_up_version(car) end
    end
  end
end

-- Research can put a gun on every vehicle of a kind.
local function on_research_changed(event)
  local cars = {}
  for _, mount in pairs(storage.mounts) do
    if mount.car.valid and mount.car.force == event.research.force then
      for _, gun in pairs(kind_of(mount.car).guns) do
        if gun.unlocked_by == event.research.name then table.insert(cars, mount.car) end
      end
    end
  end
  for _, car in pairs(cars) do set_up_version(car) end
end
script.on_event(defines.events.on_research_finished, on_research_changed)
script.on_event(defines.events.on_research_reversed, on_research_changed)

script.on_init(set_up_all)
script.on_configuration_changed(set_up_all)

script.on_event(defines.events.on_tick, function(event)
  collect_colors()
  play_effects(event.tick)
  for id, mount in pairs(storage.mounts) do
    local car = mount.car
    if not car.valid then
      -- The pictures go away with the car.
      remove_turrets(mount)
      remove_pilot(mount)
      storage.mounts[id] = nil
    else
      mount.health = car.health
      if is_researched(car.force, FUSION_TECHNOLOGY) then
        run_on_fusion(mount)
        if (event.tick + id) % GRID_TICKS == 0 then power_grid(car) end
      elseif kind_of(car).refuels and (event.tick + id) % CHECK_TICKS == 0 then
        refuel(car)
      end
      if (event.tick + id) % STORM_ROLL_TICKS == 0 then charge_in_storm(mount) end
      check_retreat(mount)
      follow_pilot(mount)
      if mount.route then follow_route(mount) end
      brake(mount)
      local checking = (event.tick + id) % CHECK_TICKS == 0
      if checking then
        set_speed(car)
        choose_flame(mount)
        set_up_pilot(mount)
      end
      if mount.shadow.valid then animate(mount, event.tick) end
      if kind_of(car).siege then run_siege_mode(mount, event.tick) end
      local target
      for _, gun in pairs(kind_of(car).guns) do
        if checking then reload(car, gun) end
        local turret = update_turret(mount, gun)
        if turret and turret.type ~= "artillery-turret" then target = target or turret.shooting_target end
      end
      hold_fire(mount, event.tick)
      local gun = parked_gun(car)
      if gun or mount.risen then raise_gun(mount, gun, event.tick) end
      if not turn_to_artillery(mount, event.tick) then aim_visible_gun(car, target) end
    end
  end
end)

local filters = {{filter = "type", type = "car"}}

local function on_built(event)
  if not kind_of(event.entity) then return end
  set_up_version(event.entity)
end
script.on_event(defines.events.on_built_entity, on_built, filters)
script.on_event(defines.events.on_robot_built_entity, on_built, filters)
script.on_event(defines.events.script_raised_built, on_built, filters)
script.on_event(defines.events.script_raised_revive, on_built, filters)

-- Picking the car up returns the added guns with it, but not the built-in
-- reactor.
local function on_mined(event)
  local id = event.entity.unit_number
  local mount = kind_of(event.entity) and storage.mounts[id]
  if not mount then return end
  remove_turrets(mount)
  remove_pilot(mount)
  event.buffer.remove{name = FUSION_REACTOR, count = 1}
  for _, gun in pairs(added_guns(event.entity)) do
    event.buffer.insert{name = gun.weapon, count = 1, quality = mount.weapon_qualities[gun.key] or "normal"}
  end
  storage.mounts[id] = nil
end
script.on_event(defines.events.on_player_mined_entity, on_mined, filters)
script.on_event(defines.events.on_robot_mined_entity, on_mined, filters)

-- The panel beside the car's own window: the weapon slot, colour sliders, the home spot,
-- and a checkbox for each gun

-- Car colours are half transparent; the preview bar should not be.
local function solid(color)
  return {r = color.r, g = color.g, b = color.b}
end

local function opened_mount(player_index)
  local car = game.get_player(player_index).opened
  if not car or car.object_name ~= "LuaEntity" or not kind_of(car) then return end
  return storage.mounts[car.unit_number]
end

local function home_text(mount)
  local home = mount.home
  if not home or home.surface ~= mount.car.surface.index then return {"jet-car-gui.home-spawn"} end
  return {"jet-car-gui.home-at", math.floor(home.x), math.floor(home.y)}
end

-- The game's Bonuses window can't list a bonus made by a script, so this adds a block of
-- the same style next to it.
local function show_bonus(player)
  local relative = player.gui.relative
  if relative[BONUS] then relative[BONUS].destroy() end
  local bonuses = {}
  for _, bonus in ipairs({
    {"jet-car-gui.speed-bonus", tuning_bonus(player.force)},
    {"jet-car-gui.braking-bonus", braking_bonus(player.force)},
    {"jet-car-gui.acid-bonus", acid_bonus(player.force)}
  }) do
    if bonus[2] > 0 then table.insert(bonuses, {bonus[1], string.format("%.4g", bonus[2] * 100)}) end
  end
  if not bonuses[1] then return end
  local block = relative.add{
    type = "frame",
    name = BONUS,
    direction = "vertical",
    style = "bonus_card_frame",
    anchor = {
      gui = defines.relative_gui_type.bonus_gui,
      position = defines.relative_gui_position.right
    }
  }
  block.add{type = "sprite", sprite = "item/jet-car"}
  block.add{type = "label", caption = {"jet-car-gui.vehicles"}, style = "caption_label"}
  for _, caption in ipairs(bonuses) do block.add{type = "label", caption = caption} end
end

script.on_event(defines.events.on_gui_opened, function(event)
  if event.gui_type == defines.gui_type.bonus then
    show_bonus(game.get_player(event.player_index))
    return
  end
  local car = event.entity
  if not kind_of(car) then return end
  local relative = game.get_player(event.player_index).gui.relative
  if relative[PANEL] then relative[PANEL].destroy() end
  local mount = storage.mounts[car.unit_number]
  if not mount then return end
  local panel = relative.add{
    type = "frame",
    name = PANEL,
    direction = "vertical",
    caption = {"entity-name." .. kind_of(car).name},
    anchor = {
      gui = defines.relative_gui_type.car_gui,
      position = defines.relative_gui_position.right,
      name = car.name
    }
  }

  -- Laid out like the spidertron's window: the guns on the left, and next to them when
  -- they fire by themselves. Each gun's own box is under it.
  local content = panel.add{
    type = "frame", direction = "vertical", style = "inside_shallow_frame_with_padding_and_vertical_spacing"
  }
  local targeting = is_researched(car.force, TARGETING_TECHNOLOGY)
  local top = content.add{type = "flow", direction = "horizontal"}
  -- One column for each gun that can't be taken out, then one for each weapon slot.
  local columns, slots = {}, {}
  for _, gun in ipairs(kind_of(car).guns) do
    if not gun.fit then
      if has_gun(car, gun) then table.insert(columns, {gun = gun}) end
    elseif not slots[gun.fit] then
      slots[gun.fit] = true
      table.insert(columns, {fit = gun.fit, gun = gun_in(car, gun.fit), empty = gun})
    end
  end
  local guns = top.add{type = "table", column_count = #columns}
  for _, column in ipairs(columns) do
    local gun = column.gun
    if column.fit then
      guns.add{
        type = "sprite-button",
        name = column.fit == 1 and WEAPON_SLOT or WEAPON_SLOT .. "-" .. column.fit,
        tags = {fit = column.fit},
        style = "slot_button",
        sprite = gun and "item/" .. gun.weapon or "utility/empty_gun_slot",
        quality = gun and (mount.weapon_qualities[gun.key] or "normal") or nil,
        tooltip = kind_of(car).name == "jet-car" and {"jet-car-gui.weapon-tooltip"}
          or {"jet-car-gui.tank-weapon-tooltip", prototypes.item[column.empty.weapon].localised_name}
      }
    else
      guns.add{type = "sprite", sprite = "item/" .. gun.icon, tooltip = prototypes.item[gun.icon].localised_name}
    end
  end
  if targeting then
    for _, column in ipairs(columns) do
      local gun = column.gun
      if gun then
        guns.add{
          type = "checkbox",
          name = PANEL .. "-" .. gun.key,
          tooltip = {"jet-car-gui." .. gun.key .. "-tooltip"},
          state = mount.auto[gun.key]
        }
      else
        guns.add{type = "empty-widget"}
      end
    end
    local when = top.add{type = "flow", direction = "vertical"}
    when.style.left_margin = 24
    when.add{type = "label", caption = {"jet-car-gui.auto-targeting"}}
    for _, box in pairs(GUNNER_BOXES) do
      when.add{
        type = "checkbox",
        name = PANEL .. "-" .. box.name,
        caption = {"jet-car-gui." .. box.name},
        state = mount[box.key]
      }
    end
  end

  content.add{type = "line"}
  content.add{type = "label", caption = {"jet-car-gui.color"}}
  local swatch = content.add{type = "progressbar", name = SWATCH, value = 1}
  swatch.style.color = solid(mount.color)
  for _, channel in pairs(CHANNELS) do
    content.add{type = "label", caption = {"jet-car-gui." .. channel.name}}
    content.add{
      type = "slider",
      name = PANEL .. "-" .. channel.name,
      minimum_value = 0,
      maximum_value = 255,
      value_step = 1,
      value = math.floor(mount.color[channel.key] * 255 + 0.5)
    }
  end

  if is_researched(car.force, RETREAT_TECHNOLOGY) then
    content.add{type = "line"}
    content.add{type = "label", caption = {"jet-car-gui.auto-retreat"}}
    content.add{
      type = "checkbox",
      name = RETREAT,
      caption = {"jet-car-gui.retreat"},
      tooltip = {"jet-car-gui.retreat-tooltip"},
      state = mount.retreat
    }
    content.add{type = "label", name = HOME, caption = home_text(mount)}
    content.add{type = "button", name = HOME_BUTTON, caption = {"jet-car-gui.set-home"}}
  end
end)

script.on_event(defines.events.on_gui_click, function(event)
  local name = event.element.name
  local fit = event.element.tags.fit
  if not fit and name ~= HOME_BUTTON then return end
  local mount = opened_mount(event.player_index)
  if not mount then return end
  if fit then
    use_weapon_slot(game.get_player(event.player_index), mount, fit)
  else
    local car = mount.car
    mount.home = {surface = car.surface.index, x = car.position.x, y = car.position.y}
    event.element.parent[HOME].caption = home_text(mount)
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
  if event.element.name == RETREAT then
    local mount = opened_mount(event.player_index)
    if mount then mount.retreat = event.element.state end
    return
  end
  for _, box in pairs(GUNNER_BOXES) do
    if event.element.name == PANEL .. "-" .. box.name then
      local mount = opened_mount(event.player_index)
      if mount then mount[box.key] = event.element.state end
      return
    end
  end
  local mount = opened_mount(event.player_index)
  for _, gun in pairs(mount and kind_of(mount.car).guns or {}) do
    if event.element.name == PANEL .. "-" .. gun.key then mount.auto[gun.key] = event.element.state end
  end
end)
