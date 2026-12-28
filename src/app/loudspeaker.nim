## Let the player hear what the game wants them to. Without a device for it, or if it does not work,
## the game goes on in silence.

import sdl
import ../ui/sounds

type Loudspeaker* = object
  device: AudioDeviceID ## 0 until there is something to hear
  isBroken: bool
  crowd, speech: AudioStream
  noises: array[8, AudioStream] ## at the same time, as in version 96/97
  crowdNoise: string ## to be heard again and again

const
  noiseSpec = AudioSpec(format: AUDIO_U8, channels: 1, freq: noiseRate)
  speechSpec = AudioSpec(format: AUDIO_S16LE, channels: 1, freq: speechRate)
  # As loud as in version 96/97:
  loudestThere = 127
  crowdLoudness = 20 / loudestThere
  noiseLoudness = 100 / loudestThere
  crowdAhead = 2 ## so many times it is laid ready, in case the window is held up

proc addStream(speaker: Loudspeaker; spec: AudioSpec; loudness: float): AudioStream =
  ## Something that can be heard beside the others.
  var spec = spec
  result = createAudioStream(addr spec, addr spec)
  ensure result != nil
  ensure setAudioStreamGain(result, cfloat(loudness))
  ensure bindAudioStream(speaker.device, result)

proc open(speaker: var Loudspeaker) =
  ensure initSubSystem(INIT_AUDIO)
  speaker.device = openAudioDevice(AUDIO_DEVICE_DEFAULT_PLAYBACK, nil)
  ensure speaker.device != 0
  speaker.crowd = speaker.addStream(noiseSpec, crowdLoudness)
  speaker.speech = speaker.addStream(speechSpec, 1)
  for noise in speaker.noises.mitems: noise = speaker.addStream(noiseSpec, noiseLoudness)

proc put(stream: AudioStream; recording: string) =
  ensure putAudioStreamData(stream, cstring(recording), cint(recording.len))

proc say(speaker: Loudspeaker; recording: string) =
  ensure clearAudioStream(speaker.speech)
  speaker.speech.put(recording)
  ensure flushAudioStream(speaker.speech) # or its very end would wait for more

proc makeNoise(speaker: Loudspeaker; recording: string) =
  ## If there are too many already, this one is not heard.
  for noise in speaker.noises:
    if getAudioStreamAvailable(noise) == 0:
      noise.put(recording)
      ensure flushAudioStream(noise)
      return

proc endAll(speaker: var Loudspeaker) =
  speaker.crowdNoise = ""
  for stream in @[speaker.crowd, speaker.speech] & @(speaker.noises):
    ensure clearAudioStream(stream)

proc obey(speaker: var Loudspeaker; sound: Sound) =
  case sound.kind
  of crowdBegins: speaker.crowdNoise = sound.recording
  of noiseBegins: speaker.makeNoise(sound.recording)
  of speechBegins: speaker.say(sound.recording)
  of speechEnds: ensure clearAudioStream(speaker.speech)
  of allEnds: speaker.endAll

proc goOn(speaker: Loudspeaker) =
  ## Let the crowd go on.
  if speaker.crowdNoise == "": return
  while getAudioStreamQueued(speaker.crowd) < crowdAhead * speaker.crowdNoise.len:
    speaker.crowd.put(speaker.crowdNoise)

proc play*(speaker: var Loudspeaker; sounds: seq[Sound]) =
  ## Begin with these, and go on with what there was. This has to be called again and again.
  if speaker.isBroken: return
  try:
    if speaker.device == 0:
      if sounds.len == 0: return
      speaker.open
    for sound in sounds: speaker.obey(sound)
    speaker.goOn
  except SdlError: speaker.isBroken = true

proc close*(speaker: var Loudspeaker) =
  if speaker.device == 0: return
  for stream in @[speaker.crowd, speaker.speech] & @(speaker.noises):
    if stream != nil: destroyAudioStream(stream)
  closeAudioDevice(speaker.device)
  speaker = Loudspeaker()
