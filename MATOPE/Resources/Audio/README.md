# Audio

Recorded pronunciations, one folder per voice:

```
trencherd/00001_trencherd.m4a   ← free voice
barney/00001_barney.m4a         ← opens with any purchase
carla/00001_carla.m4a           ← opens with any purchase
```

Example sentences are in `examples/`, named `<id>_<meaning number>_<voice>.m4a`
(e.g. `00003_02_trencherd.m4a` = ゴロゴロ, second meaning). Only Trencherd reads
the examples for now; other voices fall back to it, then to the system voice.

The file name is `<audio or id>_<voice>.m4a`. The voice is part of the name
because Xcode copies resources into the app flat, so three files called
`00001.m4a` would clash.

- If the chosen voice has no file, the Trencherd file plays, then `<id>.m4a`,
  then the Japanese system voice (ja-JP).
- Words not yet in the app keep their audio in `WordBank/audio/<voice>/`;
  `WordBank/tools/merge_volume.py` moves it here when a volume is released.
- Formats: m4a (recommended), mp3, aac, wav, caf

This README is excluded from the app bundle.
