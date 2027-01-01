# Fire tablet

Fire HD 10 Kids Pro 2023 (KFTUWI, Android 11, Mali-G52, 1920 x 1200). Same rules and speeds as the PC. It is for
one player only, by touch or with a controller ([why](design-decisions.md#the-game)). The differences are in scripts/tablet.gd (`Tablet.on`).

Try it on a PC: `godot --path . --rendering-method gl_compatibility -- --tablet`. That shows the look, never the speed.

## What we learned about speed
- **Memory leak:** 3D MSAA with a scale below 1 leaks memory on Mali chips
  ([Godot issue 126228](https://github.com/godotengine/godot/issues/126228)). Version 0.1 was closed after 2 minutes. Never combine them.
- **Speed sinks with time**, 48 to 10 FPS in minutes, whatever is drawn: finished pictures wait ever longer for the screen.
  The cure is asking Android for new screen buffers at match start and when the speed sinks (screen_watch.gd). A short blink is
  possible. It is not the child's profile, heat, memory, touch or the processor, and drawing less does not help.
  Mech Brawler has the same open fault and could use the same cure, if the parent asks.
- So compare speeds only between runs of the same length. SPEED TEST on the tablet's menu tries everything twice for this
  reason. The game logs its speed in lines starting "SPEED now".
- Blasts are solid shapes that shrink away, with one see-through ball and ring each, because see-through layers are what a
  tablet draws slowest. EFFECTS starts on LOW: fewer of everything and no blast light. Its cost in play is unmeasured.
  MAX (see-through smoke by the hundred) is never made on the tablet.
- Each stiff part of a mech is joined into one mesh (`Tablet.lighten`), kept apart for each kind of mech. Parts that move
  must stay their own pieces.

| Version | Measured in play |
|---|---|
| 0.1 | 20 to 25 FPS, crashed |
| 0.8 | 43 to 50 FPS for 10 minutes, one opponent, SHARP |
| 0.9, as Tanker | 34 to 44 FPS, average 38; "stayed smooth". Why it is lower than 0.8 is unknown |

## Build and install
1. Put `version/code` and `version/name` in export_presets.cfg up by one.
2. On the parent's PC, in a git worktree of its own so their folder isn't disturbed:
   `powershell -ExecutionPolicy Bypass -File tools\build_android.ps1`. It makes ..\builds\TitanGuard.apk.
   The signing key is only on that PC. The cloud can export only with a throwaway key, so never hand out that APK.
3. Installing closes a running game, so wait until nobody is playing.
4. The parent wants it on the child's profile only (Android user 12): `adb install --user 12 -r <apk>`. That can still put it on
   the others, so then run `adb shell pm uninstall --user N com.titanguard.game` for users 0, 10 and 11.
   Don't use the script's `-Install`: it doesn't choose a profile.
5. The package is com.titanguard.game, with no permissions. Never touch com.mechbrawler.game or its saves.
