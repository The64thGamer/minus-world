extends Node
const EDGE_PERCENT := 0.20
const RIVER_WIDTH := 0.1

#Tile = 2 Bytes for tile index, 
#		1 Byte for state
#		1 Byte for animation frame
#		2 Bytes for age

enum worldGenType{
	version1,
	version2,
}

func create_world(x:int, y:int, z:int, w:int):
	var fileName = str(x)+"_"+str(y)+"_"+str(z)+"_"+str(w)

	var rng := RandomNumberGenerator.new()
	rng.seed = absi(hash(Vector3i(x, y, z)) ^ (int((SaveDirector.get_stats() as Dictionary).get("global_seed", 0)) * 0x9E3779B1))
	var width := rng.randi_range(20, 3000)
	var height := rng.randi_range(20, 3000)

	var data = generate_terrain(width, height, rng.seed, Vector3(x,y,z))

	var meta : Dictionary
	meta.set("created_version", ProjectSettings.get_setting("application/config/version"))
	meta.set("current_version", ProjectSettings.get_setting("application/config/version"))
	meta.set("created_time", Time.get_datetime_string_from_system(true, true))
	meta.set("width", width)
	meta.set("height", height)
	SaveDirector.save_world(data, fileName)
	SaveDirector.save_world_metadata(meta, fileName)

func generate_terrain(width:int, height:int, noise_seed:int, xyz : Vector3, type:worldGenType = worldGenType.version2) -> PackedByteArray:
	match(type):
		worldGenType.version1:
			return generate_v1(width,height,noise_seed,xyz)
		worldGenType.version2:
			return generate_v2(width,height,noise_seed,xyz)
		_:
			return generate_v2(width,height,noise_seed,xyz)

func generate_v2(width:int, height:int, noise_seed:int, xyz : Vector3) -> PackedByteArray:
	const TILE_WATER = 6
	const TILE_FLOWER = 0
	const TILE_SAND = 5
	const TILE_ROCK = 3
	const TILE_COBBLE = 4
	const TILE_GRASS = 1
	
	const SAND_EXTRA_DEPTH = 0.3
	const SAND_DEPTH = 0.47
	const WATER_DEPTH = 0.4
	const MOUNTAIN_DEPTH = 0.1
	const GRASS_MIN = 0.15
	const GRASS_MAX = 0.2
	
	const LAND_REMAP_LOW = 0.0
	const LAND_REMAP_HI = 0.5
	const EDGE_WATER_DISTANCE = 20.0
	const EDGE_RAMP_DISTANCE = 100.0
	const RANDOMBEACHROCKCHANCE = 0.4
	const LANDMARK_MAX_DISTANCE = 100.0
	
	var pureNoise = RandomNumberGenerator.new()
	pureNoise.seed = noise_seed
	
	var noiseContinentalnessLow = FastNoiseLite.new()
	noiseContinentalnessLow.noise_type = FastNoiseLite.TYPE_PERLIN
	noiseContinentalnessLow.seed = noise_seed
	noiseContinentalnessLow.fractal_octaves = 4
	noiseContinentalnessLow.frequency = 0.005
	noiseContinentalnessLow.offset = xyz

	var noiseContinentalnessHigh = noiseContinentalnessLow.duplicate()
	noiseContinentalnessHigh.fractal_octaves = 6
	noiseContinentalnessHigh.frequency = 0.0055
	
	var noiseErosion = FastNoiseLite.new()
	noiseErosion.noise_type = FastNoiseLite.TYPE_PERLIN
	noiseErosion.seed = pureNoise.randi()
	noiseErosion.fractal_octaves = 5
	noiseErosion.frequency = 0.01
	noiseErosion.offset = xyz
	
	var landmark = Vector2(width * 0.5 + pureNoise.randf_range(-width * 0.2, width * 0.2), height * 0.5 + pureNoise.randf_range(-height * 0.2, height * 0.2))
	
	var buffer := StreamPeerBuffer.new()
	for ty in height:
		for tx in width:
			var tile = TILE_WATER
			var distancefromedge = (min(min(tx, ty), min(width - 1 - tx, height - 1 - ty)) - EDGE_WATER_DISTANCE) / EDGE_RAMP_DISTANCE
			var distancefromLandmark = clampf(1.0 - Vector2(tx, ty).distance_to(landmark) / LANDMARK_MAX_DISTANCE, 0.0, 1.0)
			var pureRandom = pureNoise.randf()
			
			var sampleContinentalnessLow = noiseContinentalnessLow.get_noise_2d(tx,ty)
			var sampleContinentalnessHigh = noiseContinentalnessHigh.get_noise_2d(tx,ty)
			var sampleErosion = noiseErosion.get_noise_2d(tx,ty)
			
			var waterValue = 0
			waterValue += distancefromedge
			waterValue += pureRandom * 0.001
			waterValue *= remap(sampleContinentalnessLow,-1,1,LAND_REMAP_LOW,LAND_REMAP_HI)
			waterValue += distancefromLandmark
			waterValue = clampf(waterValue,0,1)
			
			var sandValue = 0
			sandValue += distancefromedge 
			sandValue -= pureRandom * 0.005
			sandValue *= remap(sampleContinentalnessHigh,-1,1,LAND_REMAP_LOW,LAND_REMAP_HI)
			sandValue += distancefromLandmark
			sandValue = clampf(sandValue,0,1)
			
			var mountainValue = waterValue
			mountainValue -= remap(sampleErosion,-1,1,0,1.0)
			mountainValue = clampf(mountainValue,0,1)
			
			var grassValue = 0
			grassValue += remap(sampleErosion,-1,1,0,1.0)
			grassValue = clampf(grassValue,0,1)
			
			#Generate Start
			if waterValue > WATER_DEPTH:
				if sandValue < SAND_EXTRA_DEPTH || waterValue < SAND_DEPTH:
					if pureRandom / pow(distancefromedge,2) >= RANDOMBEACHROCKCHANCE:
						tile = TILE_COBBLE
					else:
						tile = TILE_SAND
				elif sandValue >= SAND_DEPTH:
					if mountainValue > MOUNTAIN_DEPTH:
						tile = TILE_ROCK
					elif grassValue > GRASS_MIN && mountainValue < GRASS_MAX:
						tile = TILE_GRASS
					else:
						tile = TILE_FLOWER
				else:
					tile = TILE_FLOWER
				
			buffer.put_u16(tile)
			buffer.put_u8(0)
			buffer.put_u8(0)
			buffer.put_u16(0)
	return buffer.data_array


func generate_v1(width:int, height:int, noise_seed:int, xyz : Vector3) -> PackedByteArray:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.seed = noise_seed
	noise.offset = xyz
	noise.frequency = 0.05

	var rivers := FastNoiseLite.new()
	rivers.noise_type = FastNoiseLite.TYPE_CELLULAR
	rivers.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	rivers.seed = noise_seed + 1
	rivers.frequency = 0.01
	rivers.domain_warp_enabled = true
	rivers.domain_warp_amplitude = 20.0

	var rng := RandomNumberGenerator.new()
	rng.seed = noise_seed
	var edgeSize := mini(width, height) * EDGE_PERCENT

	var buffer := StreamPeerBuffer.new()
	for ty in height:
		for tx in width:
			var value = noise.get_noise_2d(tx, ty)
			var tile = clampi(int((value * 1.5 * 0.5 + 0.5) * 6.0), 0, 5)

			var edgeDist := mini(mini(tx, ty), mini(width - 1 - tx, height - 1 - ty))
			var edgeChance := clampf(1.0 - edgeDist / edgeSize, 0.0, 1.0)
			var isRiver := rivers.get_noise_2d(tx, ty) < -1.0 + RIVER_WIDTH
			if rng.randf() < edgeChance || isRiver:
				tile = 6

			buffer.put_u16(tile)
			buffer.put_u8(0)
			buffer.put_u8(0)
			buffer.put_u16(0)
	return buffer.data_array
