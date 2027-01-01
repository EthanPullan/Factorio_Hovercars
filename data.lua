-- The jet car is a copy of the base car with mech armor's flight rules, and the jet tank
-- is the same for the base tank. Copying keeps their guns, lights, sounds and stats.

local collision_masks = data.raw["utility-constants"]["default"].default_collision_masks
local character = data.raw["character"]["character"]

local grid = {
  type = "equipment-grid",
  name = "jet-car-equipment-grid",
  width = 6,
  height = 6,
  equipment_categories = {"armor"}
}

-- Gives a copy of a ground vehicle mech armor's flight, and what every jet vehicle has.
local function make_flying(vehicle, name)
  vehicle.name = name
  vehicle.minable.result = name
  vehicle.trash_inventory_size = data.raw["spider-vehicle"]["spidertron"].trash_inventory_size -- adds logistics
  -- Same mask a character has while flying in mech armor: collides with nothing.
  vehicle.collision_mask = table.deepcopy(character.flying_collision_mask or collision_masks["character/flying"])
  vehicle.terrain_friction_modifier = 0 -- ground type does not change speed
  vehicle.has_belt_immunity = true
  vehicle.track_particle_triggers = nil -- no wheel dust or splashes
  vehicle.energy_source.fuel_categories = {"chemical", "jet-car-reactor"}
  vehicle.render_layer = "air-object" -- draw above the buildings it flies over
end

local car = table.deepcopy(data.raw["car"]["car"])
make_flying(car, "jet-car")
car.equipment_grid = grid.name
car.max_health = 1000 -- the game adds 30% per quality level
car.inventory_size = 40
car.friction_force = car.friction_force * 1.25
car.braking_force = car.braking_force * 1.4

-- Pictures. Frame sizes and shifts are listed in graphics/*-sheets.json. Every
-- sheet has 8 columns and starts facing north, turning clockwise.
local GRAPHICS = "__jet-car__/graphics/"

local function sheet(name, width, height, shift)
  return {
    filename = GRAPHICS .. name .. ".png", -- the name starts with the vehicle's
    priority = "low",
    width = width,
    height = height,
    scale = 0.5,
    shift = shift,
    line_length = 8
  }
end

-- Landing: the game cannot change a car's picture by state, so the shadow is taken
-- off the car and drawn by control.lua, which slides it away in flight and back
-- under the car on landing. Directions become frames, so the script can pick one.
local function split_off_shadow(vehicle)
  local shadow = {type = "animation", name = vehicle.name .. "-shadow", layers = {}}
  for _, layer in pairs(vehicle.animation.layers) do
    if layer.draw_as_shadow then
      local frames = table.deepcopy(layer)
      frames.frame_count = layer.direction_count
      frames.direction_count = nil
      frames.max_advance = nil
      -- The base game lists every sheet twice, once per wheel frame. Keep one of each.
      local seen, stripes = {}, {}
      for _, stripe in pairs(layer.stripes) do
        if not seen[stripe.filename] then
          seen[stripe.filename] = true
          table.insert(stripes, table.deepcopy(stripe))
        end
      end
      frames.stripes = stripes
      table.insert(shadow.layers, frames)
    end
  end
  local turret_layers = {}
  for _, layer in pairs(vehicle.turret_animation.layers) do
    if not layer.draw_as_shadow then table.insert(turret_layers, layer) end
  end
  vehicle.turret_animation.layers = turret_layers
  data:extend({shadow})
end
split_off_shadow(car)

local hull = sheet("jet-car-hull", 211, 175, util.by_pixel(2.25, -8.75))
local hull_mask = sheet("jet-car-hull-mask", 186, 148, util.by_pixel(2, -2))
hull_mask.apply_runtime_tint = true
for _, layer in pairs({hull, hull_mask}) do
  layer.direction_count = 64
  layer.repeat_count = 2 -- the car's lights need the same number of frames
end
car.animation = {layers = {hull, hull_mask}}
car.icon = GRAPHICS .. "jet-car-icon.png"
car.icon_size = 64

-- Moving parts, also drawn by control.lua, which picks the frame:
--   gear and its colour mask: 8 steps for each direction, from folded to wheels down
-- An animation can have 255 frames at most, so each part is split into four, with 16
-- directions each. There are two of those in a file.
local function moving_part(name, width, height, shift, frames_per_direction)
  local frame_count = 16 * frames_per_direction
  for quarter = 0, 3 do
    local animation = sheet(name .. "-" .. math.floor(quarter / 2) + 1, width, height, shift)
    animation.type = "animation"
    animation.name = name .. "-" .. quarter
    animation.frame_count = frame_count
    animation.y = quarter % 2 * frame_count / animation.line_length * height
    data:extend({animation})
  end
end

moving_part("jet-car-gear", 229, 179, util.by_pixel(2.25, -4.25), 8)
moving_part("jet-car-gear-mask", 225, 173, util.by_pixel(2.25, -4.25), 8)

-- The glow under the wheels in flight, one frame for each direction.
local rings = sheet("jet-car-rings", 195, 139, util.by_pixel(2.25, -7.25))
rings.type = "animation"
rings.name = "jet-car-rings"
rings.frame_count = 64
rings.blend_mode = "additive"
rings.draw_as_glow = true
data:extend({rings})

-- The jet's flame, one for each kind of fuel (see FLAMES in control.lua). They point up,
-- and control.lua turns them. Some have smoke under them.
local function flame_layer(name, glow)
  local layer = sheet(name, 128, 320, {0, 0})
  layer.frame_count = 16
  layer.blend_mode = glow and "additive" or nil
  layer.draw_as_glow = glow
  return layer
end

for _, look in pairs({"default", "smoky", "organic", "solid", "rocket", "nuclear", "fusion"}) do
  local layers = {flame_layer("jet-car-flame-" .. look, true)}
  if look == "smoky" or look == "organic" then
    table.insert(layers, 1, flame_layer("jet-car-smoke-" .. look, false))
  end
  data:extend({{type = "animation", name = "jet-car-flame-" .. look, layers = layers}})
end

local item = table.deepcopy(data.raw["item-with-entity-data"]["car"])
item.name = "jet-car"
item.icon = car.icon
item.icon_size = car.icon_size
item.place_result = "jet-car"
item.order = "b[personal-transport]-c[jet-car]"
item.weight = 1 * tons -- same as mech armor: one per rocket

local recipe = table.deepcopy(data.raw["recipe"]["mech-armor"])
recipe.name = "jet-car"
recipe.results = {{type = "item", name = "jet-car", amount = 1}}
table.insert(recipe.ingredients, {type = "item", name = "car", amount = 1})

local technology = table.deepcopy(data.raw["technology"]["mech-armor"]) -- keeps its science packs
technology.name = "jet-car"
technology.icon = GRAPHICS .. "jet-car-technology.png"
technology.icon_size = 256
technology.prerequisites = {"mech-armor", "automobilism"}
technology.effects = {{type = "unlock-recipe", recipe = "jet-car"}}
technology.unit.count = 1000

-- The fusion drive's reactor, which control.lua keeps in the fuel slot once researched.
-- data-final-fixes.lua gives it the speed of the best fuel. Only jet cars burn it.
data:extend({
  {type = "fuel-category", name = "jet-car-reactor"},
  {
    type = "item",
    name = "jet-car-fusion-reactor",
    icon = data.raw["item"]["fusion-reactor-equipment"].icon,
    icon_size = data.raw["item"]["fusion-reactor-equipment"].icon_size,
    hidden = true,
    auto_recycle = false,
    stack_size = 1, -- fills the slot, so no other fuel goes in
    fuel_value = "1GJ", -- never runs out, as control.lua keeps it full
    fuel_categories = {"jet-car-reactor"}
  }
})

-- Versions of the car. Its guns and trunk size are fixed in its prototype, so there is a
-- hidden car for each combination, named in this order:
--   jet-car [-railgun or -tesla] [-quality] [-with-quality of the gun]
-- control.lua swaps in the right one. All of them look and are called the same.

data:extend({grid, car, item, recipe, technology})

local function add_version(vehicle, name, guns, inventory_size)
  local version = table.deepcopy(vehicle)
  version.name = name
  version.localised_name = {"entity-name." .. vehicle.name}
  version.localised_description = {"entity-description." .. vehicle.name}
  version.hidden = true
  version.inventory_size = inventory_size
  version.placeable_by = {item = vehicle.name, count = 1}
  for _, gun in pairs(guns) do table.insert(version.guns, gun) end
  if guns[1] then
    table.insert(version.flags, "not-blueprintable") -- or a blueprint would give the guns for free
  end
  data:extend({version})
end

-- A car's guns get longer range from the car's quality, but the game shows no quality on
-- them. This is a gun fitted at a quality of its own: it shows that quality's badge, and
-- if it is better than the car, it adds the rest of its range.
local function range_multiplier(quality)
  return quality.range_multiplier or math.min(1 + 0.1 * quality.level, 3)
end

local function quality_gun(gun_name, car_quality, gun_quality)
  local gun = table.deepcopy(data.raw["gun"][gun_name])
  gun.name = "jet-car-" .. gun_name .. "-" .. car_quality.name .. "-" .. gun_quality.name
  if data.raw["gun"][gun.name] then return gun.name end -- every jet vehicle uses the same ones
  gun.localised_name = {"item-name." .. gun_name}
  gun.hidden = true
  gun.auto_recycle = false
  gun.icons = gun.icons or {{icon = gun.icon, icon_size = gun.icon_size}}
  gun.icon = nil
  local badge = gun_quality.icons and gun_quality.icons[1] or gun_quality
  local size = badge.icon_size or 64
  table.insert(gun.icons, {icon = badge.icon, icon_size = size, scale = 16 / size, shift = {-8, 8}})
  gun.attack_parameters.range = gun.attack_parameters.range
    * math.max(1, range_multiplier(gun_quality) / range_multiplier(car_quality))
  data:extend({gun})
  return gun.name
end

local qualities = {data.raw["quality"]["normal"]}
for _, quality in pairs(data.raw["quality"]) do
  if quality.level > 0 then table.insert(qualities, quality) end
end

-- The trunk grows like a chest's: 30% per quality level.
local function trunk_size(vehicle, quality)
  if quality.level == 0 then return vehicle.inventory_size end
  return math.floor(vehicle.inventory_size
    * (quality.inventory_size_multiplier or quality.default_multiplier or 1 + 0.3 * quality.level))
end

local function add_versions(vehicle)
  for suffix, gun in pairs({[""] = false, ["-railgun"] = "railgun", ["-tesla"] = "teslagun"}) do
    for _, quality in pairs(qualities) do
      local name, inventory_size = vehicle.name .. suffix, trunk_size(vehicle, quality)
      if quality.level > 0 then name = name .. "-" .. quality.name end
      if name ~= vehicle.name then add_version(vehicle, name, {gun or nil}, inventory_size) end
      for _, own in pairs(gun and qualities or {}) do
        if own.level > 0 then
          add_version(vehicle, name .. "-with-" .. own.name, {quality_gun(gun, quality, own)}, inventory_size)
        end
      end
    end
  end
end
add_versions(car)

-- The jet tank. It has the tank's cannon and flamethrower, a combat shotgun in place of the
-- machine gun, and slots to add a railgun and a tesla gun. Research puts artillery on it.

local tank = table.deepcopy(data.raw["car"]["tank"])
make_flying(tank, "jet-tank")
tank.max_health = 4000
tank.inventory_size = 20
tank.equipment_grid = "spidertron-equipment-grid"
tank.consumption = "1500kW" -- about 75 km/h on coal
tank.friction_force = tank.friction_force * 1.25
tank.braking_force = tank.braking_force * 1.4
tank.rotation_speed = tank.rotation_speed * 2
tank.energy_source.fuel_inventory_size = 1 -- the fusion drive's reactor needs the slot to itself
tank.energy_source.smoke = nil -- the jets have their own
-- The tank's cannon, but it reaches further.
local cannon = table.deepcopy(data.raw["gun"]["tank-cannon"])
cannon.name = "jet-tank-cannon"
cannon.localised_name = {"item-name.tank-cannon"}
cannon.attack_parameters.range = 40
-- The same as the tank's own flamethrower, but reaches as far as the one carried by hand.
local flamethrower = table.deepcopy(data.raw["gun"]["tank-flamethrower"])
flamethrower.name = "jet-tank-flamethrower"
flamethrower.localised_name = {"item-name.tank-flamethrower"}
flamethrower.attack_parameters.range = data.raw["gun"]["flamethrower"].attack_parameters.range
tank.guns = {cannon.name, "combat-shotgun", flamethrower.name}
-- The gun's shadow turns with the turret, so it is a picture of its own.
local gun_shadow
for _, layer in pairs(tank.turret_animation.layers) do
  if layer.draw_as_shadow then gun_shadow = table.deepcopy(layer) end
end
gun_shadow.type = "animation"
gun_shadow.name = "jet-tank-gun-shadow"
gun_shadow.frame_count = gun_shadow.direction_count
gun_shadow.direction_count = nil
split_off_shadow(tank)

-- Its artillery rises out of the turret to fire, so a shot leaves half a second after it is
-- ordered. That time comes off the reload, which starts after the shot.
local tank_artillery = table.deepcopy(data.raw["gun"]["artillery-wagon-cannon"])
tank_artillery.name = "jet-tank-artillery"
tank_artillery.localised_name = {"item-name.artillery-wagon-cannon"}
-- The game's own gun has the same icon as the tank's cannon.
tank_artillery.icon = data.raw["item"]["artillery-turret"].icon
tank_artillery.icon_size = data.raw["item"]["artillery-turret"].icon_size
tank_artillery.attack_parameters.warmup = 30 -- ARTILLERY_WARMUP in control.lua
tank_artillery.attack_parameters.cooldown = tank_artillery.attack_parameters.cooldown - 30

-- The script draws the body below the turret, so that the tracks can fold under it. This
-- picture is only for the tank in the player's hand; the versions have none.
local tank_hull = sheet("jet-tank-hull", 270, 214, util.by_pixel(0, -10))
local tank_mask = sheet("jet-tank-hull-mask", 208, 167, util.by_pixel(0, -21.25))
tank_mask.apply_runtime_tint = true
for _, layer in pairs({tank_hull, tank_mask}) do
  layer.direction_count = 64
  layer.repeat_count = 2
end
tank.animation = {layers = {tank_hull, tank_mask}}
tank.icon = GRAPHICS .. "jet-tank-icon.png"
tank.icon_size = 64
moving_part("jet-tank-body", 270, 216, util.by_pixel(0, -9.5), 8)
moving_part("jet-tank-body-mask", 208, 167, util.by_pixel(0, -21.25), 8)

-- The siege walls: 6 steps for each direction, from just out to down. A file has 32 directions.
for half = 0, 1 do
  local walls = sheet("jet-tank-walls-" .. half + 1, 261, 192, util.by_pixel(0.25, 3.5))
  walls.type = "animation"
  walls.name = "jet-tank-walls-" .. half
  walls.frame_count = 32 * 6
  walls.line_length = 12
  data:extend({walls})
end

local tank_rings = sheet("jet-tank-rings", 237, 170, util.by_pixel(0.25, -11.5))
tank_rings.type = "animation"
tank_rings.name = "jet-tank-rings"
tank_rings.frame_count = 64
tank_rings.blend_mode = "additive"
tank_rings.draw_as_glow = true

local tank_item = table.deepcopy(data.raw["item-with-entity-data"]["tank"])
tank_item.name = "jet-tank"
tank_item.icon = tank.icon
tank_item.icon_size = tank.icon_size
tank_item.place_result = "jet-tank"
tank_item.order = "b[personal-transport]-d[jet-tank]"
tank_item.weight = 1 * tons -- one per rocket, like the jet car

local tank_recipe = table.deepcopy(data.raw["recipe"]["mech-armor"])
tank_recipe.name = "jet-tank"
tank_recipe.results = {{type = "item", name = "jet-tank", amount = 1}}
table.insert(tank_recipe.ingredients, {type = "item", name = "tungsten-plate", amount = 200})
table.insert(tank_recipe.ingredients, {type = "item", name = "tank", amount = 1})

-- control.lua plays the sound when the shell leaves.
local artillery_sound = table.deepcopy(tank_artillery.attack_parameters.sound)
artillery_sound.type = "sound"
artillery_sound.name = "jet-tank-artillery"
tank_artillery.attack_parameters.sound = nil

-- The gun itself and its shadow: 11 steps for each direction, first rising, then recoil. A
-- file has 16 directions.
for quarter = 0, 3 do
  local gun = sheet("jet-tank-gun-" .. quarter + 1, 272, 215, util.by_pixel(0, -57.25))
  gun.name = "jet-tank-gun-" .. quarter
  local shadow = sheet("jet-tank-gun-shadow-" .. quarter + 1, 309, 194, util.by_pixel(94.25, 6))
  shadow.name = "jet-tank-artillery-shadow-" .. quarter
  shadow.draw_as_shadow = true
  for _, part in pairs({gun, shadow}) do
    part.type = "animation"
    part.line_length = 11
    part.frame_count = 176
  end
  data:extend({gun, shadow})
end

-- What a shot leaves behind. The flash and the smoke point up, and control.lua turns them.
local flash = sheet("jet-tank-gun-flash", 224, 288, {0, 0})
flash.line_length = 4
flash.frame_count = 12
flash.blend_mode = "additive"
flash.draw_as_glow = true
local smoke = sheet("jet-tank-gun-smoke", 256, 320, {0, 0})
smoke.frame_count = 32
local dust = sheet("jet-tank-gun-dust", 352, 256, {0, 0})
dust.frame_count = 24
dust.scale = 1
for name, effect in pairs({flash = flash, smoke = smoke, dust = dust}) do
  effect.type = "animation"
  effect.name = "jet-tank-gun-" .. name
end

data:extend({
  artillery_sound, flash, smoke, dust, cannon, flamethrower, tank_artillery, tank, gun_shadow, tank_rings, tank_item, tank_recipe
})

-- One version for each set of added weapons and each quality, named in this order:
--   jet-tank-flying [-railgun] [-tesla] [-artillery] [-quality]
-- A gun with a quality of its own would need far too many more, so on the jet tank that
-- only counts for automatic targeting.
local added_guns = {
  {key = "railgun", gun = "railgun"},
  {key = "tesla", gun = "teslagun"},
  {key = "artillery", gun = tank_artillery.name}
}
local flying_tank = table.deepcopy(tank)
flying_tank.animation = nil
flying_tank.light_animation = nil
local function add_tank_versions(prefix, vehicle)
  for set = 0, 2 ^ #added_guns - 1 do
    local suffix, guns = "", {}
    for index, added in ipairs(added_guns) do
      if math.floor(set / 2 ^ (index - 1)) % 2 == 1 then
        suffix = suffix .. "-" .. added.key
        table.insert(guns, added.gun)
      end
    end
    for _, quality in pairs(qualities) do
      local name = prefix .. suffix
      if quality.level > 0 then name = name .. "-" .. quality.name end
      add_version(vehicle, name, guns, trunk_size(vehicle, quality))
      -- Artillery costs no gun, so this one can be in a blueprint.
      if suffix == "-artillery" then data.raw["car"][name].flags = tank.flags end
    end
  end
end
add_tank_versions("jet-tank-flying", flying_tank)

-- Tanks from versions 0.10 and 0.11 had 80 slots. The game deletes what no longer fits when a
-- trunk gets smaller, so these stay as they were until control.lua has swapped them.
local old_tank = table.deepcopy(flying_tank)
old_tank.inventory_size = 80
add_tank_versions("jet-tank-version", old_tank)

-- Research. Each add-on works on every jet vehicle once researched; control.lua checks for it.

-- The research's effect: only a line of text, with the car and the add-on's picture.
local function note(name, corner_icon, corner_size, vehicle)
  vehicle = vehicle or item
  return {
    type = "nothing",
    icons = {
      {icon = vehicle.icon, icon_size = vehicle.icon_size},
      {icon = corner_icon, icon_size = corner_size, scale = 16 / corner_size, shift = {8, 8}}
    },
    effect_description = {"technology-effect." .. name}
  }
end

-- `packs` are the science packs to use; the jet car's own are added where missing.
local function add_on(name, needs, corner_name, count, packs)
  local corner = data.raw["technology"][corner_name]
  if corner.icons then corner = corner.icons[1] end
  local ingredients = table.deepcopy(packs)
  local has_pack = {}
  for _, pack in pairs(ingredients) do has_pack[pack[1]] = true end
  for _, pack in pairs(technology.unit.ingredients) do
    if not has_pack[pack[1]] then table.insert(ingredients, table.deepcopy(pack)) end
  end
  data:extend({{
    type = "technology",
    name = name,
    icons = {
      {icon = technology.icon, icon_size = technology.icon_size},
      {icon = corner.icon, icon_size = corner.icon_size, scale = 0.25, shift = {32, 32}}
    },
    prerequisites = {"jet-car", needs},
    effects = {note(name, corner.icon, corner.icon_size)},
    unit = {count = count, ingredients = ingredients, time = 60}
  }})
end

local function packs_of(technology_name)
  return data.raw["technology"][technology_name].unit.ingredients
end

add_on("jet-car-railgun", "railgun", "railgun", 1000, packs_of("railgun"))
add_on("jet-car-tesla", "tesla-weapons", "tesla-weapons", 1000, {})
add_on("jet-car-storm-charging", "lightning-collector", "lightning-collector", 500, {})
add_on("jet-car-plating", "metallurgic-science-pack", "tungsten-steel", 1000, {{"metallurgic-science-pack", 1}})
add_on(
  "jet-car-fusion", "fusion-reactor-equipment", "fusion-reactor", 2000, packs_of("fusion-reactor-equipment")
)
add_on("jet-car-autonomous-targeting", "spidertron", "gun-turret", 2000, packs_of("spidertron"))

add_on("jet-car-retreat", "jet-car-remote", "repair-pack", 1000, {})

-- Engine tuning never ends, and each level costs twice as much. It follows the upgrades
-- that are not weapons, except the fusion drive, so that it needs nothing from Aquilo.
add_on("jet-car-engine-tuning", "jet-car-plating", "engine", nil, {{"metallurgic-science-pack", 1}})
local tuning = data.raw["technology"]["jet-car-engine-tuning"]
tuning.prerequisites = {"jet-car-retreat", "jet-car-storm-charging", "jet-car-plating"}
tuning.unit.count_formula = "2^(L-1)*1000"
tuning.max_level = "infinite"
tuning.upgrade = true

add_on("jet-car-braking", "braking-force-2", "braking-force-2", nil, {})
local braking = data.raw["technology"]["jet-car-braking"]
braking.unit.count_formula = "500*L"
braking.max_level = 5
braking.upgrade = true

-- The jet tank itself, for after the spidertron, and its own artillery upgrade. It shares all
-- the jet car's upgrades.

-- All the science packs that these technologies use, one of each.
local function packs_of_all(names)
  local packs, seen = {}, {}
  for _, name in pairs(names) do
    for _, pack in pairs(packs_of(name)) do
      if not seen[pack[1]] then
        seen[pack[1]] = true
        table.insert(packs, table.deepcopy(pack))
      end
    end
  end
  return packs
end

local tank_technology = {
  type = "technology",
  name = "jet-tank",
  icon = GRAPHICS .. "jet-tank-technology.png",
  icon_size = 256,
  prerequisites = {"jet-car", "tank", "spidertron", "metallurgic-science-pack"},
  effects = {{type = "unlock-recipe", recipe = "jet-tank"}},
  unit = {
    count = 10000,
    ingredients = packs_of_all({"jet-car", "spidertron", "artillery"}), -- artillery has the metallurgic pack
    time = 60
  }
}
data:extend({tank_technology})

local artillery_technology = data.raw["technology"]["artillery"]
data:extend({{
  type = "technology",
  name = "jet-tank-artillery",
  icons = {
    {icon = tank_technology.icon, icon_size = tank_technology.icon_size},
    {icon = artillery_technology.icon, icon_size = artillery_technology.icon_size, scale = 0.25, shift = {32, 32}}
  },
  prerequisites = {"jet-tank", "artillery"},
  effects = {note("jet-tank-artillery", artillery_technology.icon, artillery_technology.icon_size, tank_item)},
  unit = {count = 5000, ingredients = table.deepcopy(tank_technology.unit.ingredients), time = 60}
}})

-- Acid resistance never ends, like engine tuning. The tank's own packs already have both the
-- agricultural one (from the spidertron) and the metallurgic one.
local acid = {icon = data.raw["fluid"]["sulfuric-acid"].icon, icon_size = data.raw["fluid"]["sulfuric-acid"].icon_size or 64}
data:extend({{
  type = "technology",
  name = "jet-tank-acid-resistance",
  icons = {
    {icon = tank_technology.icon, icon_size = tank_technology.icon_size},
    {icon = acid.icon, icon_size = acid.icon_size, scale = 64 / acid.icon_size, shift = {32, 32}}
  },
  prerequisites = {"jet-tank", "agricultural-science-pack"},
  effects = {note("jet-tank-acid-resistance", acid.icon, acid.icon_size, tank_item)},
  unit = {count_formula = "2^(L-1)*1000", ingredients = table.deepcopy(tank_technology.unit.ingredients), time = 60},
  max_level = "infinite",
  upgrade = true
}})

-- Autonomous targeting: base game gun turrets, invisible and untouchable, that
-- control.lua keeps on top of the car, one for each of its guns.

local turret = table.deepcopy(data.raw["ammo-turret"]["gun-turret"])
local empty = {
  filename = "__core__/graphics/empty.png",
  width = 1,
  height = 1,
  direction_count = 1
}
turret.name = "jet-car-turret"
turret.localised_name = {"entity-name.jet-car"}
turret.icon = item.icon
turret.icon_size = item.icon_size
turret.hidden = true
turret.flags = {
  "placeable-off-grid", "not-on-map", "not-blueprintable", "not-deconstructable", "hide-alt-info",
  "no-automated-item-insertion", "no-automated-item-removal" -- control.lua loads it
}
turret.selectable_in_game = false
turret.minable = nil
turret.fast_replaceable_group = nil
turret.next_upgrade = nil
turret.corpse = nil
turret.dying_explosion = nil
turret.collision_mask = {layers = {}}
turret.is_military_target = false
turret.alert_when_attacking = false
turret.heating_energy = nil -- must not freeze on Aquilo
turret.circuit_connector = nil
turret.circuit_wire_max_distance = nil
turret.water_reflection = nil
turret.preparing_sound = nil
turret.folding_sound = nil
turret.graphics_set = {}
turret.folded_animation = empty
turret.preparing_animation = nil
turret.prepared_animation = nil
turret.attacking_animation = nil
turret.folding_animation = nil
turret.attack_parameters = table.deepcopy(data.raw["gun"]["vehicle-machine-gun"].attack_parameters)

local railgun_turret = table.deepcopy(turret)
railgun_turret.name = "jet-car-railgun-turret"
railgun_turret.attack_parameters = table.deepcopy(data.raw["gun"]["railgun"].attack_parameters)
railgun_turret.attack_parameters.health_penalty = -10 -- like the railgun turret, prefer healthy targets

-- A railgun shot damages everything in its line, which for a turret sitting on the
-- car would include the car. Automatic shots use this round, which only hits enemies.
-- control.lua trades normal railgun ammo for it as it loads the turret.
local railgun_round = table.deepcopy(data.raw["ammo"]["railgun-ammo"])
railgun_round.name = "jet-car-railgun-round"
railgun_round.localised_name = {"item-name.railgun-ammo"}
railgun_round.hidden = true
railgun_round.ammo_type.action.force = "enemy"

local tesla_turret = table.deepcopy(turret)
tesla_turret.name = "jet-car-tesla-turret"
tesla_turret.attack_parameters = table.deepcopy(data.raw["gun"]["teslagun"].attack_parameters)

data:extend({turret, railgun_turret, railgun_round, tesla_turret})

-- The jet tank's other guns. data-final-fixes.lua makes the rounds they fire.
for name, gun in pairs({
  ["jet-tank-cannon-turret"] = "jet-tank-cannon",
  ["jet-tank-flamethrower-turret"] = "jet-tank-flamethrower",
  ["jet-tank-shotgun-turret"] = "combat-shotgun"
}) do
  local tank_turret = table.deepcopy(turret)
  tank_turret.name = name
  tank_turret.localised_name = {"entity-name.jet-tank"}
  tank_turret.icon = tank_item.icon
  tank_turret.icon_size = tank_item.icon_size
  tank_turret.attack_parameters = table.deepcopy(data.raw["gun"][gun].attack_parameters)
  data:extend({tank_turret})
end

local artillery = table.deepcopy(data.raw["artillery-turret"]["artillery-turret"])
artillery.name = "jet-tank-artillery-turret"
artillery.localised_name = {"entity-name.jet-tank"}
artillery.icon = tank_item.icon
artillery.icon_size = tank_item.icon_size
artillery.gun = tank_artillery.name
artillery.turret_rotation_speed = tank.turret_rotation_speed -- as they turn together
for _, field in pairs({
  "hidden", "flags", "selectable_in_game", "collision_mask", "is_military_target", "alert_when_attacking"
}) do
  artillery[field] = table.deepcopy(turret[field])
end
for _, field in pairs({
  "minable", "fast_replaceable_group", "next_upgrade", "corpse", "dying_explosion", "heating_energy",
  "circuit_connector", "circuit_wire_max_distance", "water_reflection", "base_picture", "base_shift",
  "cannon_barrel_pictures", "cannon_base_pictures", "drawing_box_vertical_extension", "rotating_sound"
}) do
  artillery[field] = nil
end
data:extend({artillery})

-- Remote control: the game's own spidertron remote. It only works on spidertrons, so each
-- car has a hidden one that control.lua keeps in the same place. The remote selects and
-- counts that one, and control.lua flies the car where it is sent.
local spidertron_remote = data.raw["spidertron-remote"]["spidertron-remote"]

local remote_technology = {
  type = "technology",
  name = "jet-car-remote",
  icons = {
    {icon = technology.icon, icon_size = technology.icon_size},
    {icon = spidertron_remote.icon, icon_size = 64, scale = 1, shift = {32, 32}}
  },
  prerequisites = {"jet-car"},
  effects = {note("jet-car-remote", spidertron_remote.icon, 64)},
  unit = table.deepcopy(technology.unit)
}
remote_technology.unit.count = 500

local pilot_leg = table.deepcopy(data.raw["spider-leg"]["spidertron-leg-1"])
pilot_leg.name = "jet-car-pilot-leg"
pilot_leg.collision_mask = {layers = {}}
pilot_leg.graphics_set = {}
pilot_leg.working_sound = nil
pilot_leg.walking_sound_volume_modifier = 0
pilot_leg.resistances = nil
-- It must not walk off by itself.
pilot_leg.initial_movement_speed = 0.0001
pilot_leg.movement_acceleration = 0.0001

local pilot = table.deepcopy(data.raw["spider-vehicle"]["spidertron"])
pilot.name = "jet-car-pilot"
pilot.localised_name = {"entity-name.jet-car"}
pilot.icon = item.icon
pilot.icon_size = item.icon_size
pilot.hidden = true
pilot.flags = {
  "placeable-neutral", "player-creation", "placeable-off-grid", "not-blueprintable", "not-deconstructable", "hide-alt-info"
}
pilot.collision_mask = {layers = {}}
pilot.selection_priority = 1 -- the car itself comes first
pilot.minimap_representation = car.minimap_representation
pilot.selected_minimap_representation = car.selected_minimap_representation
pilot.height = 0.1
pilot.drawing_box_vertical_extension = nil
pilot.alert_icon_shift = nil
pilot.inventory_size = 1
pilot.trash_inventory_size = 0
pilot.chunk_exploration_radius = 0
pilot.allow_passengers = false
pilot.allow_remote_driving = false
pilot.is_military_target = false
pilot.alert_when_damaged = false
pilot.surface_conditions = nil
for _, field in pairs({
  "minable", "guns", "equipment_grid", "graphics_set", "working_sound", "corpse", "dying_explosion",
  "resistances", "factoriopedia_simulation"
}) do
  pilot[field] = nil
end
pilot.spider_engine = {
  legs = {{leg = pilot_leg.name, mount_position = {0, 0}, ground_position = {0, -1}, walking_group = 1}}
}

local shortcut = table.deepcopy(data.raw["shortcut"]["give-spidertron-remote"])
shortcut.name = "jet-car-remote"
shortcut.localised_name = {"shortcut-name.jet-car-remote"}
shortcut.technology_to_unlock = "jet-car-remote"
shortcut.icon = GRAPHICS .. "jet-car-shortcut-56.png"
shortcut.icon_size = 56
shortcut.small_icon = GRAPHICS .. "jet-car-shortcut-24.png"
shortcut.small_icon_size = 24

local tank_pilot = table.deepcopy(pilot)
tank_pilot.name = "jet-tank-pilot"
tank_pilot.localised_name = {"entity-name.jet-tank"}
tank_pilot.icon = tank_item.icon
tank_pilot.icon_size = tank_item.icon_size
tank_pilot.minimap_representation = tank.minimap_representation
tank_pilot.selected_minimap_representation = tank.selected_minimap_representation
tank_pilot.selection_box = tank.selection_box

data:extend({remote_technology, pilot_leg, pilot, tank_pilot, shortcut})
