extends RefCounted
## Authored worlds visited in order, at the existing background travel cadence.
## Color values describe the material in shadow, in light, and its signature feature.
## Zero atmosphere density, no ring, and zero moons are intentional properties.

enum Surface {
	EARTH, GAS, GLACIER, CANYON, VOLCANIC, OCEAN, STRATA, IMPACT,
	CLOUD, GARDEN, POLAR, ENGINEERED, DUNES, CITIES, OBSIDIAN,
}

const COUNT := 30
const TRAVEL_SPEED := 22.0
const OFFSCREEN_SPACE := 2200.0
const ENTRY_MARGIN := 300.0

static func pass_index(arena_height: float, seconds: float) -> int:
	return floori((seconds * TRAVEL_SPEED + arena_height * 0.40 + ENTRY_MARGIN) / (arena_height + OFFSCREEN_SPACE))

static func moon(radius: float, orbit: Vector2, phase: float, color: String, surface: int = 0) -> Dictionary:
	return {"radius":radius, "orbit":orbit, "phase":phase, "color":Color(color), "surface":surface}

static func ring(inner: float, outer: float, angle: float, tilt: float, color: String, pattern: int) -> Dictionary:
	return {"extent":Vector4(inner,outer,angle,tilt), "tint":Color(color), "pattern":pattern}

static func world(title: String, geology: String, mode: int, material: String, position_size: Vector2,
		shape: Vector4, feature: Vector4, atmosphere: String, moons: Array, rings: Dictionary = {}) -> Dictionary:
	var palette := material.split(" ")
	return {
		"title":title, "geology":geology, "mode":mode,
		"palette":PackedColorArray([Color(palette[0]),Color(palette[1]),Color(palette[2])]),
		"center":position_size.x, "radius":position_size.y,
		# Texture scale, axial tilt, initial rotation and polar flattening.
		"shape":shape,
		# Landmark latitude/longitude in object coordinates, size and intensity.
		"feature":feature, "atmosphere":Color(atmosphere), "moons":moons, "rings":rings,
	}

static func worlds() -> Array[Dictionary]:
	return [
		world("Earth", "Blue Marble ocean and continents", Surface.EARTH, "17304a 578d91 c4dae6",
			Vector2(0.47,148), Vector4(1.0,0.11,0.16,1.0), Vector4(0,0,0.2,0.4), "65b0e28c",
			[moon(0.22,Vector2(1.38,1.12),-1.60,"7c8c9a")]),
		world("Eidolon", "Ivory equatorial bands and a broad, dense belt", Surface.GAS, "554631 b8a17a fce1a6",
			Vector2(0.53,127), Vector4(1.28,0.18,-0.14,0.89), Vector4(-0.27,0.16,0.23,0.65), "c6aa7e45",
			[moon(0.14,Vector2(2.12,1.03),0.25,"c0a180")],ring(1.24,2.03,-0.31,0.37,"bfb48ae8",0)),
		world("Brinewake", "Steel-blue ice shelves over dark brine", Surface.GLACIER, "142d46 679fb5 c5e2e4",
			Vector2(0.62,147), Vector4(0.82,-0.16,0.36,0.99), Vector4(-0.20,-0.12,0.29,1.0), "8bd4e776",
			[moon(0.17,Vector2(1.56,1.18),-2.64,"849eae",1),moon(0.105,Vector2(1.70,1.51),-0.42,"aec0ce",1)]),
		world("Kharis", "Iron-red canyons and fractured escarpments", Surface.CANYON, "402625 a7613d d99966",
			Vector2(0.37,136), Vector4(1.15,-0.32,0.06,0.99), Vector4(-0.02,0.08,0.32,1.0), "ae695831",[]),
		world("Caldera", "Basalt plates split by glowing magma", Surface.VOLCANIC, "191d23 59423c ff9a48",
			Vector2(0.55,153), Vector4(1.05,0.18,0.19,1.0), Vector4(-0.12,-0.21,0.29,0.9), "c36d3937",
			[moon(0.17,Vector2(1.65,1.13),-2.50,"83604c",2)]),
		world("Nacre", "Pearl cloud spirals with a diffuse ice halo", Surface.CLOUD, "494967 b0a5b2 f0dfda",
			Vector2(0.45,110), Vector4(0.68,0.33,0.12,0.96), Vector4(-0.23,-0.14,0.49,1.0), "b49fc2a7",
			[moon(0.13,Vector2(2.34,1.05),-0.28,"a4b5bf",1)],ring(1.24,2.35,0.21,0.25,"c5badc80",3)),
		world("Rhodon", "Tilted rose quartz strata and a mineral ridge", Surface.STRATA, "41293c 9f637e f0b7b8",
			Vector2(0.36,122), Vector4(1.4,0.65,-0.13,1.0), Vector4(-0.25,0.08,0.24,0.8), "986d9246",
			[moon(0.21,Vector2(1.60,1.10),-0.55,"b9a9ae"),moon(0.09,Vector2(1.95,1.66),0.32,"7b6778")]),
		world("Umbra", "Cold charcoal crust with a single giant impact basin", Surface.IMPACT, "141f29 4f5f70 929da4",
			Vector2(0.67,112), Vector4(0.9,0.14,-0.08,1.0), Vector4(-0.29,-0.12,0.43,1.0), "00000000",[]),
		world("Vesper", "Indigo jets around a broad counter-rotating cyclone", Surface.GAS, "202947 5156a2 9ab9ed",
			Vector2(0.43,162), Vector4(1.68,-0.28,0.24,0.86), Vector4(-0.20,0.07,0.36,1.0), "6d8ad3a3",
			[moon(0.13,Vector2(1.55,1.26),0.41,"b37e65",2)]),
		world("Selene", "Dry pale regolith with a chain of overlapping craters", Surface.IMPACT, "3d4148 929a9a d1c6aa",
			Vector2(0.47,116), Vector4(1.46,-0.38,0.14,1.0), Vector4(-0.10,-0.22,0.21,0.8), "00000000",
			[moon(0.12,Vector2(1.39,1.29),-2.74,"8f9b9d"),moon(0.08,Vector2(1.73,1.45),-1.09,"8b7b73"),moon(0.10,Vector2(1.95,1.23),0.21,"a6b2b0")]),
		world("Viridian", "Green coastal shelves, turquoise channels and cloud wisps", Surface.GARDEN, "183c45 647c45 b2bd7d",
			Vector2(0.65,141), Vector4(0.92,0.32,0.27,1.0), Vector4(-0.07,-0.18,0.26,0.59), "64c2ba8f",
			[moon(0.12,Vector2(1.45,1.13),-2.93,"a69072")]),
		world("Mnemosyne", "Ancient artificial shell with a broad equatorial trench", Surface.ENGINEERED, "172b36 526f7a 85c9d9",
			Vector2(0.38,153), Vector4(0.87,-0.55,0.04,0.96), Vector4(-0.19,-0.17,0.30,0.75), "00000000",[]),
		world("Antares", "Ochre dune belts and a huge weathered dust vortex", Surface.DUNES, "573322 a87b45 f2d08e",
			Vector2(0.61,170), Vector4(0.76,0.41,0.31,1.0), Vector4(-0.30,-0.10,0.39,0.82), "e1a55e7a",
			[moon(0.27,Vector2(1.40,1.03),-2.92,"6b5347")]),
		world("Lacuna", "Frosted broken ice with dark open leads", Surface.GLACIER, "333c57 97aeb9 d4e4ec",
			Vector2(0.44,109), Vector4(1.41,0.44,-0.18,0.97), Vector4(-0.17,0.05,0.25,0.94), "97c4da5a",[],
			ring(1.34,2.20,0.47,0.48,"97bbd6b0",1)),
		world("Saffron", "Thick sulfur clouds with a sweeping saffron front", Surface.CLOUD, "663c2d b78540 e5ce71",
			Vector2(0.36,159), Vector4(0.89,-0.17,0.23,0.95), Vector4(-0.22,-0.23,0.38,0.92), "dfb35cb3",[]),
		world("Pelagos", "A deep ocean without land and bright spiraling storm fronts", Surface.OCEAN, "102b53 346c89 c3dbea",
			Vector2(0.50,140), Vector4(1.18,-0.24,-0.06,1.0), Vector4(-0.28,-0.20,0.37,1.0), "70bde0a1",
			[moon(0.17,Vector2(1.48,1.16),-0.53,"a586a1")]),
		world("Typhon", "Copper gas bands divided by a prominent storm eye", Surface.GAS, "653b37 a77060 edc795",
			Vector2(0.64,177), Vector4(0.73,0.06,0.11,0.87), Vector4(-0.26,-0.13,0.35,1.0), "c1806675",
			[moon(0.095,Vector2(1.64,1.18),-2.55,"a98065",2),moon(0.12,Vector2(1.73,1.48),-1.91,"b3c5d0",1)]),
		world("Argent", "Silver mineral seams over a cratered metallic face", Surface.STRATA, "304049 8e9d9f d6d6c2",
			Vector2(0.37,116), Vector4(1.62,-0.68,0.15,1.0), Vector4(-0.24,-0.08,0.34,1.0), "00000000",
			[moon(0.13,Vector2(2.30,1.06),0.24,"7a8992")],ring(1.35,2.04,-0.48,0.23,"bac8c7a8",4)),
		world("Null", "Obsidian with scattered turquoise fault light", Surface.OBSIDIAN, "111d27 2d4249 55ad9f",
			Vector2(0.56,155), Vector4(1.42,0.38,-0.21,1.0), Vector4(-0.24,0.05,0.32,0.93), "41777b30",[]),
		world("Thalassa", "Temperate valleys and ivory alpine ice", Surface.POLAR, "294c50 8c8251 d3d4bb",
			Vector2(0.48,149), Vector4(1.06,-0.48,0.29,1.0), Vector4(-0.13,-0.14,0.25,0.72), "8ebca775",
			[moon(0.19,Vector2(1.39,1.22),1.08,"a1a5a6",1)]),
		world("Cerulea", "A blue ice giant with steeply tilted jets", Surface.GAS, "253f68 668eba d5d5e8",
			Vector2(0.53,116), Vector4(1.10,0.78,0.03,0.90), Vector4(-0.18,0.22,0.21,0.58), "83acd1a9",
			[moon(0.14,Vector2(1.54,1.19),-2.57,"90b2c5",1),moon(0.12,Vector2(1.79,1.53),-0.27,"bab3bd")],
			ring(1.36,2.14,0.62,0.25,"7b9bc0ad",1)),
		world("Fenrir", "Dark hematite and deeply eroded impact terraces", Surface.IMPACT, "492a2e 98665c d5a986",
			Vector2(0.61,133), Vector4(1.24,0.27,0.08,0.99), Vector4(-0.35,0.10,0.32,0.95), "9d61582a",
			[moon(0.13,Vector2(1.57,1.17),-2.98,"7b6963")]),
		world("Acheron", "Brimstone vents below a dense dark debris belt", Surface.VOLCANIC, "211a24 6b5444 e2bc61",
			Vector2(0.44,114), Vector4(1.53,-0.25,0.08,0.98), Vector4(-0.26,0.03,0.37,0.8), "9b77534c",[],
			ring(1.30,2.16,-0.23,0.45,"a78b5cea",2)),
		world("Isolde", "Frosted lavender haze over an oblique cloud wave", Surface.CLOUD, "3d3d62 8e86af c1cbe5",
			Vector2(0.58,142), Vector4(1.59,-0.50,0.09,0.94), Vector4(-0.12,-0.27,0.28,0.88), "aaa2d2a1",
			[moon(0.18,Vector2(1.55,1.27),-2.64,"aab8cb",1),moon(0.085,Vector2(1.78,1.54),0.23,"9993aa")]),
		world("Beryl", "Glassy green ice shelves and a thin double ring", Surface.GLACIER, "183d42 5a9c88 c5d9a0",
			Vector2(0.49,122), Vector4(0.60,-0.34,0.21,1.0), Vector4(-0.27,-0.09,0.43,1.0), "79ba8a83",
			[moon(0.17,Vector2(1.79,1.15),0.77,"91b0a5",1)],ring(1.41,2.07,0.27,0.34,"a6b79cab",1)),
		world("Mirage", "Salmon dunes bisected by a dark sinuous canyon", Surface.DUNES, "5b3f4c b68177 f4d0a6",
			Vector2(0.37,147), Vector4(1.35,-0.70,0.10,1.0), Vector4(-0.21,0.13,0.36,1.0), "d69b8a6b",[]),
		world("Nocturne", "Twilight archipelagos and settlement lights", Surface.CITIES, "193451 53615a eac988",
			Vector2(0.62,154), Vector4(1.22,0.45,-0.08,1.0), Vector4(-0.13,-0.16,0.30,0.72), "85b0d794",
			[moon(0.15,Vector2(1.62,1.06),-2.56,"7b8b9e")]),
		world("Anvil", "Silver-blue constructed shell with segmented conduits", Surface.ENGINEERED, "262a34 858c92 e8ac6c",
			Vector2(0.38,131), Vector4(1.52,0.35,0.03,0.93), Vector4(-0.24,-0.14,0.26,0.95), "00000000",
			[moon(0.17,Vector2(1.58,1.21),-0.45,"7f7e8d",3)]),
		world("Prometheus", "Red-hot collapsed calderas in a scorched crust", Surface.VOLCANIC, "382329 784348 f78a56",
			Vector2(0.59,177), Vector4(0.71,-0.48,0.21,1.0), Vector4(-0.30,-0.05,0.43,1.0), "b45b5453",
			[moon(0.13,Vector2(1.58,1.18),-2.94,"8a7065",2),moon(0.095,Vector2(1.67,1.42),-2.05,"a79a8e")]),
		world("Terminus", "Red mineral plains against a broad cap of clean ice", Surface.POLAR, "44363f a4715c d1e4e6",
			Vector2(0.50,125), Vector4(0.75,0.40,-0.14,0.97), Vector4(-0.10,-0.21,0.41,1.0), "b5b8d49f",
			[moon(0.16,Vector2(1.89,1.24),-2.65,"8b9fae",1),moon(0.095,Vector2(2.32,1.54),-0.54,"b19485",2),
				moon(0.11,Vector2(2.02,1.59),1.23,"afafb6")],ring(1.30,2.16,0.14,0.38,"b5c3d6ca",4)),
	]
