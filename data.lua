-- The jet car is a copy of the base car with mech armor's flight rules.
-- Copying keeps the base car's gun, lights, sounds and stats.

local collision_masks = data.raw["utility-constants"]["default"].default_collision_masks
local character = data.raw["character"]["character"]

local grid = {
  type = "equipment-grid",
  name = "jet-car-equipment-grid",
  width = 6,
  height = 6,
  equipment_categories = {"armor"}
}

local car = table.deepcopy(data.raw["car"]["car"])
car.name = "jet-car"
car.minable.result = "jet-car"
car.equipment_grid = grid.name
car.max_health = 1000 -- the game adds 30% per quality level
-- Same mask a character has while flying in mech armor: collides with nothing.
car.collision_mask = table.deepcopy(character.flying_collision_mask or collision_masks["character/flying"])
car.terrain_friction_modifier = 0 -- ground type does not change speed
car.friction_force = car.friction_force * 1.25
car.braking_force = car.braking_force * 1.4
car.has_belt_immunity = true
car.track_particle_triggers = nil -- no wheel dust or splashes
car.render_layer = "air-object" -- draw above the buildings it flies over

-- Pictures. Frame sizes and shifts are listed in graphics/jet-car-sheets.json. Every
-- sheet has 8 columns and starts facing north, turning clockwise.
local GRAPHICS = "__jet-car__/graphics/jet-car-"

local function sheet(name, width, height, shift)
  return {
    filename = GRAPHICS .. name .. ".png",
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
local shadow = {type = "animation", name = "jet-car-shadow", layers = {}}

for _, layer in pairs(car.animation.layers) do
  if layer.draw_as_shadow then
    local frames = table.deepcopy(layer)
    frames.frame_count = layer.direction_count
    frames.direction_count = nil
    frames.max_advance = nil
    -- The base car lists every sheet twice, once per wheel frame. Keep one of each.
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
for _, layer in pairs(car.turret_animation.layers) do
  if not layer.draw_as_shadow then table.insert(turret_layers, layer) end
end
car.turret_animation.layers = turret_layers

local hull = sheet("hull", 211, 175, util.by_pixel(2.25, -8.75))
local hull_mask = sheet("hull-mask", 186, 148, util.by_pixel(2, -2))
hull_mask.apply_runtime_tint = true
for _, layer in pairs({hull, hull_mask}) do
  layer.direction_count = 64
  layer.repeat_count = 2 -- the car's lights need the same number of frames
end
car.animation = {layers = {hull, hull_mask}}
car.icon = GRAPHICS .. "icon.png"
car.icon_size = 64

-- Moving parts, also drawn by control.lua, which picks the frame:
--   gear and its colour mask: 8 steps for each direction, from folded to wheels down
--   glow of the jet and rings: 4 flickering frames for each direction
-- An animation can have 255 frames at most, so each part is split into four, with 16
-- directions each. There are two of those in a file.
local function moving_part(name, width, height, shift, frames_per_direction)
  local frame_count = 16 * frames_per_direction
  for quarter = 0, 3 do
    local animation = sheet(name .. "-" .. math.floor(quarter / 2) + 1, width, height, shift)
    animation.type = "animation"
    animation.name = "jet-car-" .. name .. "-" .. quarter
    animation.frame_count = frame_count
    animation.y = quarter % 2 * frame_count / animation.line_length * height
    if name == "glow" then
      animation.blend_mode = "additive"
      animation.draw_as_glow = true
    end
    data:extend({animation})
  end
end

data:extend({shadow})
moving_part("gear", 229, 179, util.by_pixel(2.25, -4.25), 8)
moving_part("gear-mask", 225, 173, util.by_pixel(2.25, -4.25), 8)
moving_part("glow", 337, 239, util.by_pixel(2.25, -8.25), 4)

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
technology.icon = GRAPHICS .. "technology.png"
technology.icon_size = 256
technology.prerequisites = {"mech-armor", "automobilism"}
technology.effects = {{type = "unlock-recipe", recipe = "jet-car"}}
technology.unit.count = 1000

-- Versions of the car. Its guns, grid size and trunk size are fixed in its prototype, so
-- there is a hidden car for each combination, named in this order:
--   jet-car [-fusion] [-railgun or -tesla] [-quality]
-- control.lua swaps in the right one. All of them look and are called the same.

-- The fusion drive's grid: the normal one, with a bay for a fixed reactor on its right.
-- The bay is five columns wide: an empty one, then the reactor's four. A car picked up
-- keeps its grid in the item, and the plain item's car has no room for a bay, so these
-- cars have an item of their own.
local BAY_WIDTH = 5
local REACTOR_SIZE = 4

local fusion_grid = table.deepcopy(grid)
fusion_grid.name = "jet-car-fusion-equipment-grid"
fusion_grid.width = grid.width + BAY_WIDTH
fusion_grid.equipment_categories = {"armor", "jet-car-reactor"}

-- What is fixed in the bay. The category keeps it out of every other grid, and
-- control.lua puts it back if someone takes it out.
local function add_fixed_equipment(equipment)
  equipment.categories = {"jet-car-reactor"}
  equipment.take_result = equipment.name
  local held = table.deepcopy(data.raw["item"]["fusion-reactor-equipment"])
  held.name = equipment.name
  held.localised_name = equipment.localised_name
  held.place_as_equipment_result = equipment.name
  held.hidden = true
  held.auto_recycle = false
  data:extend({equipment, held})
end

data:extend({{type = "equipment-category", name = "jet-car-reactor"}})

local reactor = table.deepcopy(data.raw["generator-equipment"]["fusion-reactor-equipment"])
reactor.name = "jet-car-fusion-reactor"
add_fixed_equipment(reactor)

-- Quality makes the grid taller, so there is a cover for each height. It fills the bay
-- around the reactor. It is belt immunity because every equipment must be something, and
-- the car is immune already.
local covered_heights = {}
for _, quality in pairs(data.raw["quality"]) do
  local height = grid.height + (quality.equipment_grid_height_bonus or quality.level)
  if not covered_heights[height] then
    covered_heights[height] = true
    local reactor_top = math.floor((height - REACTOR_SIZE) / 2) -- the same in control.lua
    local points = {}
    for y = 0, height - 1 do
      for x = 0, BAY_WIDTH - 1 do
        local in_reactor = x >= BAY_WIDTH - REACTOR_SIZE and y >= reactor_top and y < reactor_top + REACTOR_SIZE
        if not in_reactor then table.insert(points, {x, y}) end
      end
    end
    local cover = table.deepcopy(data.raw["belt-immunity-equipment"]["belt-immunity-equipment"])
    cover.name = "jet-car-reactor-bay-" .. height
    cover.localised_name = {"equipment-name.jet-car-reactor-bay"}
    cover.localised_description = {"equipment-description.jet-car-reactor-bay"}
    cover.sprite = {filename = "__core__/graphics/empty.png", width = 1, height = 1}
    cover.background_color = {0.08, 0.08, 0.08}
    cover.background_border_color = {0.08, 0.08, 0.08}
    cover.shape = {type = "manual", width = BAY_WIDTH, height = height, points = points}
    cover.energy_consumption = "1W"
    add_fixed_equipment(cover)
  end
end

local fusion_item = table.deepcopy(item)
fusion_item.name = "jet-car-fusion"
fusion_item.localised_name = {"entity-name.jet-car"}
fusion_item.place_result = "jet-car-fusion"
fusion_item.hidden = true

-- Railgun cars used to be a separate item. Those already made can still be placed.
local railgun_item = table.deepcopy(item)
railgun_item.name = "jet-car-railgun"
railgun_item.place_result = "jet-car-railgun"
railgun_item.hidden = true
railgun_item.icons = {
  {icon = item.icon},
  {icon = data.raw["gun"]["railgun"].icon, scale = 0.25, shift = {8, 8}}
}
railgun_item.icon = nil

data:extend({grid, fusion_grid, car, item, fusion_item, railgun_item, recipe, technology})

local function add_version(name, fusion, gun, inventory_size)
  local version = table.deepcopy(car)
  version.name = name
  version.localised_name = {"entity-name.jet-car"}
  version.localised_description = {"entity-description.jet-car"}
  version.hidden = true
  version.inventory_size = inventory_size
  version.placeable_by = {{item = "jet-car", count = 1}}
  if fusion then
    version.equipment_grid = fusion_grid.name
    version.minable.result = "jet-car-fusion"
    version.placeable_by = {{item = "jet-car-fusion", count = 1}, {item = "jet-car", count = 1}}
  end
  if gun then
    table.insert(version.guns, gun)
    table.insert(version.flags, "not-blueprintable") -- or a blueprint would give the gun for free
  end
  data:extend({version})
end

for _, fusion in pairs({"", "-fusion"}) do
  for suffix, gun in pairs({[""] = false, ["-railgun"] = "railgun", ["-tesla"] = "teslagun"}) do
    local name = "jet-car" .. fusion .. suffix
    if name ~= "jet-car" then add_version(name, fusion ~= "", gun, car.inventory_size) end
    -- The trunk grows like a chest's: 30% per quality level.
    for _, quality in pairs(data.raw["quality"]) do
      if quality.level > 0 then
        local multiplier = quality.inventory_size_multiplier or quality.default_multiplier or 1 + 0.3 * quality.level
        add_version(name .. "-" .. quality.name, fusion ~= "", gun, math.floor(car.inventory_size * multiplier))
      end
    end
  end
end

-- Research. Each add-on works on every jet car once researched; control.lua checks for it.

-- `packs` are the science packs to use; the jet car's own are added where missing.
local function add_on(name, needs, corner_name, count, packs)
  local corner = data.raw["technology"][corner_name]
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
    effects = {{type = "nothing", effect_description = {"technology-effect." .. name}}},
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
  "jet-car-fusion", "fusion-reactor-equipment", "fusion-reactor-equipment", 2000, packs_of("fusion-reactor-equipment")
)
add_on("jet-car-autonomous-targeting", "spidertron", "gun-turret", 2000, packs_of("spidertron"))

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
turret.hidden = true
turret.flags = {"placeable-off-grid", "not-on-map", "not-blueprintable", "not-deconstructable"}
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

-- Remote control: the game's own spidertron remote, which control.lua also answers for
-- jet cars. Its button normally waits for the spidertron research, so this adds one
-- that comes with the jet car's. The custom inputs report the remote's mouse buttons.
local spidertron_remote = data.raw["spidertron-remote"]["spidertron-remote"]

local remote_technology = {
  type = "technology",
  name = "jet-car-remote",
  icons = {
    {icon = technology.icon, icon_size = technology.icon_size},
    {icon = spidertron_remote.icon, icon_size = 64, scale = 1, shift = {32, 32}}
  },
  prerequisites = {"jet-car"},
  effects = {
    {type = "nothing", effect_description = {"technology-effect.jet-car-remote"}}
  },
  unit = table.deepcopy(technology.unit)
}
remote_technology.unit.count = 500

local shortcut = table.deepcopy(data.raw["shortcut"]["give-spidertron-remote"])
shortcut.name = "jet-car-remote"
shortcut.localised_name = {"shortcut-name.jet-car-remote"}
shortcut.technology_to_unlock = "jet-car-remote"

local function mouse_button(name, control)
  return {type = "custom-input", name = name, key_sequence = "", linked_game_control = control}
end

data:extend({
  remote_technology, shortcut,
  mouse_button("jet-car-select", "select-for-blueprint"),
  mouse_button("jet-car-send", "use-item"),
  mouse_button("jet-car-send-next", "alternative-use-item")
})
