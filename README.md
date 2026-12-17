# Tactical Air Defense & Radar Interceptor  (CEL324 COAL Lab - Fall 2026)
32-bit x86 MASM / Irvine32 game.  Edit the GitHub link + member names in the header of `main.asm`.

## Build in Visual Studio (MASM32 + Irvine32 template)
1. Create the usual Irvine32 "Assembly" project, then **Add > Existing Item** all of:
   `main.asm data.asm grid.asm entity.asm radar.asm rng.asm fileio.asm` and `defs.inc`.
2. Only `main.asm` ends with `END main`; the other modules end with plain `END`.
3. Build > Rebuild.  Run in a console of at least 80x25.

## Controls
Arrows / WASD move the target cursor, SPACE or F fires an interceptor, ESC aborts the mission.

## Rubric map
| Requirement | Where |
|---|---|
| 2D array + base-index addressing | `grid`, `markMap`, `distMap` (`[ebx+esi]`), `typeNames`/`rankTable` 2D string arrays |
| Recursion / flood fill | `FloodBlast` (grid.asm) - recursive blast radius |
| BFS with explicit queue | `BfsDistField` + `BestStep` (grid.asm), drones route around towers |
| FPU FLD/FMUL/FADD/FSTP | radar.asm: `CalcDist`, fuel cost, accuracy, `FPATAN` bearing, `WaveStats` |
| STRUCT / UNION, array of structs | `ENTITY` (8 bytes), `HISCORE`, `COORDPACK` UNION (defs.inc) |
| Scaled index | `[esi + ecx*ENT_SIZE]`, `killPts[eax*4]`, `typeNames[eax*8]` |
| TEST / BT / BTS / BTR | entity.asm, radar.asm (flags: active, visible, stealth) |
| LCG | rng.asm (seeded per wave: `gameSeed XOR wave*9E3779B1h`) |
| String primitives | `ParsePilot`: REPNE SCASB, REP MOVSB, REP STOSB, REPE CMPSB; `UpperStr`: LODSB/STOSB |
| Win32 file I/O + encryption | `SaveScores` / `LoadScores`: CreateFile, WriteFile, ReadFile; XOR+ROL cipher, RCL/RCR checksum |
| Macros, IF/ELSE, USES, ENTER/LEAVE, LEA, PROTO/INVOKE/ADDR | defs.inc macros + `DEBUG_MODE`, `CalcDist` (ENTER/LEAVE) |
| XCHG, SETcc, CMOVcc | `SortScores`, `GameTick`, `BestStep`/`NearTower`/`HandleKey` |
| Multiple modules, PUBLIC/EXTERN | 7 `.asm` files + `defs.inc` |
| Non-blocking input + timing | `ReadKey`, `Delay`, `GetTickCount` in `PlayMission` |

## Notes
* Set `DEBUG_MODE = 1` in defs.inc to show tick count and RNG state on the HUD.
* Same seed (menu option 5) replays the identical attack waves.
* Tampering with `scores.dat` is detected by the magic number + checksum.
