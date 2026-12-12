extends AudioStreamPlayer

enum SoundType {
	hover,
	select,
	scroll
}

const SOUNDS : Dictionary = {
	SoundType.hover: preload("res://assets/sounds/653382__krokulator__select.wav"),
	SoundType.select: preload("res://assets/sounds/656394__nikos34__select-2.wav"),
	SoundType.scroll: preload("res://assets/sounds/881172__oy8j__click1.wav"),
}

const MAX_SOUNDS : int = 16
const VOLUME_DB : float = -8.0 

func _ready() -> void:
	var polyphonic := AudioStreamPolyphonic.new()
	polyphonic.polyphony = MAX_SOUNDS
	stream = polyphonic
	play()

func playSound(clip : SoundType) -> void:
	var playback := get_stream_playback() as AudioStreamPlaybackPolyphonic
	playback.play_stream(SOUNDS[clip], 0.0, VOLUME_DB)
