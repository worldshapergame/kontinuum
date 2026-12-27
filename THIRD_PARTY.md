# Work of others in Kontinuum

Kontinuum itself is MIT, see [LICENSE](LICENSE).

| Part | Licence | Used for | In the app as |
| --- | --- | --- | --- |
| [Goose](https://github.com/aardappel/goose) v2026.6, by Wouter van Oortmerssen | Apache-2.0 | The language. Its compiler, so that the app can build code by itself | `libgoosec.so`, and a small runtime in the other two |
| [TinyCC](https://repo.or.cz/tinycc.git), as it comes with Goose v2026.6 | LGPL-2.1 | Turns C into machine code on the phone | `libmaker.so`, a library of its own |
| The C++ library of LLVM (libc++), as it comes with the Android NDK | Apache-2.0 with LLVM exceptions | Lists and sums for the exact places | A small part, inside `libkontinuum.so` and `libgoosec.so` |
| Agon, by the owner | the owner's own work | Build scripts, the way to build code inside the app | |

**TinyCC:** its licence gives you the right to change it. Its complete source lies in the app under `assets/source/tinycc`, unchanged. `scripts/build.py` builds `libmaker.so` from it, so you can put your own version in its place.

The full texts of the licences lie in the app under `assets/licences`.

**Only used while building, not in the app:** Android NDK and SDK tools, Java, Vulkan headers. **Only for tests:** Mesa's lavapipe, the Android emulator. The exact versions are in `tools/pins.json`.
