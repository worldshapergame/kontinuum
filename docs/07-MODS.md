# Mods

## The promise

A mod can change **anything**: numbers, materials, light, physics, the save file, the menus and the engine itself. Mods do not talk to the game through a small window. They work on the **same source code** as we do.

## How

- Every copy of the game contains its complete source: Goose, C and shaders. It is open source (MIT), so everybody may change it and share the result.
- It also contains the tools to build itself, on the phone and on the PC.
- A mod is a folder with only the files or functions it changes.
- The game puts your mods over its own source, builds, and loads the result.
- The game we ship is built in exactly this way. So a mod can do all that we can.

## Three kinds in one folder

| You change | For example | Active after |
| --- | --- | --- |
| Data | a new material, stronger gravity | at once |
| Shaders | another look, another light | seconds |
| Source | a new solver, a new tool, another tree | a rebuild and a quick restart |

## The mod manager

- A list with switches, search and sorting
- "New mod" makes a working example that you can change on the phone
- "Look inside": browse the whole game source and tap "change this" on any function
- If two mods change the same thing, it shows where, and you choose who wins
- Sets of mods to save and share
- **Safe start:** if the game fails to start because of a mod, the next start is without mods, and it says which one was the problem

## What already works

Agon tested the base for this. Goose code was compiled inside the game and could call the running engine. Goose translated 40,000 lines in about half a second on a PC. On a **real** phone this has not been proven, so Stage 0 checks the first piece of it.

## Honest limits

- The small compiler that fits into the phone app makes code 3 to 8 times slower than our own builds (measured in Agon). Shaders are not affected, and they do most of the heavy work. A mod made on a PC can bring fast code for all devices along.
- Android does not let an app replace its own installed file. So a small starter, which only loads the engine, stays fixed on the phone. Its source is included too, and the PC can build a whole new app.
- A mod that can change everything can also do harm. The manager says clearly when a mod contains source code, and shows it.
- An app shop may forbid apps that load new code. Installing the APK directly has no such problem.
