# Tech context

- WSL2, 20 cores. Godot **4.8 stable**, standard build (GDScript), at `~/.local/share/godot-dist/4.8-stable/`, linked as `~/.local/bin/godot`. Downloads were checked against the official SHA-512 list.
- Android export templates: `~/.local/share/godot/export_templates/4.8.stable/` (Android and version file only; the other platforms were not unpacked).
- Android SDK `~/Android/Sdk` (platform 36, build-tools 36.1.0), Java 21.
- No emulator and no phone attached.

## Commands (from the project folder)

| Command | Does |
|---|---|
| `test/run.sh` | Every test, in parallel |
| `tool/simulate.sh 3000` | Bot win rates for all three difficulties |
