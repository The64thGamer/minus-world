extends Node

#Tile = 2 Bytes for tile index, 
#		1 Byte for state
#		1 Byte for animation frame
#		2 Bytes for age

func create_world(x:int, y:int, z:int, w:int):
	var fileName = str(x)+"_"+str(y)+"_"+str(z)+"_"+str(w)

	var rng := RandomNumberGenerator.new()
	rng.seed = (SaveDirector.get_stats() as Dictionary).get("global_seed",0)
	var width := rng.randi_range(20, 3000)
	var height := rng.randi_range(20, 3000)

	var data := generate_terrain(width, height, rng.randi())

	var meta : Dictionary
	meta.set("created_version", ProjectSettings.get_setting("application/config/version"))
	meta.set("current_version", ProjectSettings.get_setting("application/config/version"))
	meta.set("created_time", Time.get_datetime_string_from_system(true, true))
	meta.set("width", width)
	meta.set("height", height)
	SaveDirector.save_world(data, fileName)
	SaveDirector.save_world_metadata(meta, fileName)

func generate_terrain(width:int, height:int, noise_seed:int) -> PackedByteArray:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.seed = noise_seed
	noise.frequency = 0.05 # lower = bigger blobs

	var buffer := StreamPeerBuffer.new()
	for ty in height:
		for tx in width:
			var value = noise.get_noise_2d(tx, ty)
			var tile = clampi(int((value * 1.5 * 0.5 + 0.5) * 6.0), 0, 5)

			buffer.put_u16(tile) # tile index
			buffer.put_u8(0)     # state
			buffer.put_u8(0)     # animation frame
			buffer.put_u16(0)    # age
	return buffer.data_array
