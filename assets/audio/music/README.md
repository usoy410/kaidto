# Barrio lo-fi music

User-supplied MP3s, copied unchanged:

- `harana_at_daybreak.mp3` — daytime, 06:00–18:00 (~2m35s).
- `moonlit_philippine_night.mp3` — nighttime, 18:00–06:00 (~1m02s).

`BarrioMusic`, owned by `BarrioAmbience`, loops both tracks and blends their
linear gains over five seconds when the day/night state changes. The initial
mix matches the current clock immediately. Midnight and curfew do not restart
music. Both streams keep their playback position while inaudible, so reversing
a transition does not restart the song. Map removal stops and frees both players.

Default music level is -20 dB, adjustable through `music_volume_db` independently
of creek/cricket levels. Music is non-positional and emits no gameplay noise.
The original track endings are retained; no seamless-loop edits were made.

Run `test/test_barrio_music.gd` to verify clock boundaries, crossfade reversal,
loop playback, volume and map lifetime.
