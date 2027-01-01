# Jet Car

A flying car for the late game of Factorio, unlocked after mech armor.
Needs Factorio 2.1 and Space Age.

![Three jet cars: one landed and two flying](docs/images/banner.png)

*The pictures on this page are put together from the mod's own sprites. They are not in-game screenshots.*

## What it does

<img align="right" width="260" src="docs/images/landing.gif" alt="The wheels fold flat for flight and come down for landing">

- **Flies like mech armor:** over water, lava, cliffs, trees and buildings.
- **Lands when it stops:** the wheels fold flat in flight and come down over clear ground.
- **Carries cargo:** 40 slots, a 6x6 equipment grid and 1000 health.
- **Gets better with quality:** more speed, inventory, health, weapon range and equipment space.
- **Has its own colour:** set it in the car's window. It stays, whoever drives.
- **Shows its fuel:** the jet's exhaust changes with what is burning, from sooty wood to green nuclear fuel.
- **Takes a second gun:** fit a railgun or tesla gun next to the machine gun. A gun of better quality than the car keeps its longer range.
- **Gets deliveries:** a Logistics tab with requests and trash slots, like the spidertron's.
- **Reloads itself:** its guns refill from the ammo in the trunk.

The recipe is mech armor's ingredients plus a car.

![The same car with six different exhausts, one for each kind of fuel](docs/images/exhausts.png)

## Jet tank

The same flight for the tank, for after the spidertron.

- **Six weapons at once:** next to its cannon, combat shotgun and flamethrower, add a railgun and a tesla gun in its window. Research adds artillery: a long gun that rises out of the turret to fire, only when parked.
- **Tough:** 4000 health and the tank's own resistances.
- **Siege mode:** while parked, it drops steel walls around its tracks, takes 25% less damage and recharges its shields twice as fast. With artillery, it also explores the map in range.
- **Built to fight, not to haul:** 20 slots, and a 10x6 equipment grid like the spidertron.
- **Refuels itself:** when its fuel slot runs low, it takes more out of its trunk.
- **Longer reach:** its cannon has a range of 40, against the tank's 30.
- **Slower than the jet car:** about 75 km/h on coal, against 105.
- **Shares the jet car's upgrades:** research each one once.

The recipe is mech armor's ingredients plus 200 tungsten plates and a tank. An added gun of better quality than the tank keeps its longer range only when it fires on its own.

## Research

| Research | What it adds | Also needs | Units |
|---|---|---|---:|
| **Jet car** | The car itself | Mech armor, automobilism | 1000 |
| **Remote control** | The spidertron remote selects, sends and queues jet cars like spidertrons, also with someone inside | | 500 |
| **Railgun** | A railgun fits in the weapon slot | Railgun | 1000 |
| **Tesla gun** | A tesla gun fits in the weapon slot | Tesla weapons | 1000 |
| **Autonomous targeting** | The guns fire on their own, with a checkbox for each gun and for with or without a gunner | Spidertron | 2000 |
| **Storm charging** | Fulgora's storms can charge the batteries in the grid | Lightning collector | 500 |
| **Tungsten plating** | Stops 60% of physical damage | Metallurgic science pack | 1000 |
| **Fusion drive** | No fuel needed, and as fast as the best fuel; still burns other fuel you put in. Also gives the equipment grid 2.5 MW, more with quality, without taking up space | Portable fusion reactor | 2000 |
| **Auto retreat** | An empty car flies home, or to the spawn point, when badly damaged | Remote control | 1000 |
| **Engine tuning** | 3.5% more top speed for each level, without end | Auto retreat, storm charging, tungsten plating | 1000, doubling each level |
| **Brakes** | 40% more braking for each of 5 levels | Braking force 2 | 500, and 500 more each level |
| **Jet tank** | The tank itself | Tank, spidertron, metallurgic science pack | 10000 |
| **Jet tank artillery** | Artillery on every jet tank; only fires when parked | Jet tank, artillery | 5000 |
| **Jet tank acid resistance** | Each level stops a fifth of the acid damage that still gets through, without end | Jet tank, agricultural science pack | 1000, doubling each level |

Every upgrade needs the jet car first, and applies to all your jet cars and jet tanks once researched.

## Try it from this repo

Link or copy this folder into your Factorio mods folder as `jet-car`, then restart the game.

- Windows: `%appdata%\Factorio\mods`
- macOS: `~/Library/Application Support/factorio/mods`
- Linux: `~/.factorio/mods`

In a test save, these console commands give you a fuelled start. They disable
achievements for that save.

    /c game.player.insert{name="jet-car"}
    /c game.player.insert{name="rocket-fuel", count=10}

## Make a release

`python make_zip.py` builds `jet-car_<version>.zip` for the mod portal, with the version
from `info.json`. It leaves out `art/`, the scripts that made the pictures, and `docs/`.

## License

The code is under the [MIT license](LICENSE). The pictures are derived from Factorio's own
art and belong to Wube Software, so [different terms](LICENSE-graphics.md) apply to them.
