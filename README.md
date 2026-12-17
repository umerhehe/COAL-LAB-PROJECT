# COAL-LAB-PROJECT
Real-time Tactical Air Defense &amp; Radar Interceptor built in 32-bit x86 MASM Assembly with a native Win32 GDI interface. Features double-buffered 2D rendering, x87 FPU radar sweep, BFS stealth drone pathfinding, recursive flood-fill blast craters, LCG wave seeds, and encrypted Win32 file I/O high scores. (CEL324, Bahria University)
# Tactical Air Defense & Radar Interceptor

A real-time, modular **32-bit x86 Assembly (MASM)** air defense simulation featuring a native **Win32 GDI** graphical interface, built for **CEL324 – Computer Organization and Assembly Language Lab (Fall 2026)** at **Bahria University, Islamabad**.

Defend 4 cities and a central interceptor launcher across 5 escalating waves of ballistic warheads, zig-zagging fighter jets, and BFS-guided stealth drones on a `24 × 12` tactical radar grid.

---

## Features

- **Native Win32 GDI Graphics:** Flicker-free double-buffered rendering (`CreateCompatibleDC` + `BitBlt`), custom vector polygons, rotating radar sweep beam, laser beams, and explosion effects running on a 35 ms frame timer.
- **x87 FPU Radar & Ballistics:** Live rotating radar beam projection using `FSINCOS`, Euclidean fuel deduction, and wave accuracy stats.
- **3 Hostile Threat Classes:**
  - **Warhead** (1 HP) — straight ballistic descent.
  - **Fighter Jet** (2 HP) — lateral zig-zag evasion.
  - **Stealth Drone** — evades sweeps outside radar tower range and navigates toward cities using **BFS pathfinding**.
- **Radar Towers & Proximity Lock-On:** Towers expose all contacts (including stealth drones) within 4 cells. Includes a `3 × 3` proximity lock window and `TAB` / Right-Click auto-lock.
- **Recursive Flood-Fill Craters:** Ground impacts trigger flood-fill blast craters that damage nearby cities.
- **Pilot Profiles & Fuel Scaling:** Set `CALLSIGN:RANK` (`LT`, `CAPT`, `MAJR`, `COL`) for rank-based fuel tank bonuses.
- **Deterministic Wave Replay:** Custom **Linear Congruential Generator (LCG)** seeded via `GetTickCount` or any user-entered numeric seed.
- **Encrypted Leaderboard:** Persistent high scores saved via Win32 file I/O with sorting and callsign search.

---

## Project Structure

| File | Description |
| :--- | :--- |
| `defs.inc` | Shared constants, grid dimensions, `STRUCT` definitions, and `PROTO` declarations |
| `data.asm` | Global state, `24 × 12` grid & overlay buffers, entity pool, scores, and FPU constants |
| `main.asm` | Win32 window registration, `WndProc` event loop, double-buffered GDI renderer, HUD, menus, and input |
| `grid.asm` | Map generation (cities, radar towers, base) and recursive flood-fill blast craters |
| `entity.asm` | Entity spawning, movement, stealth BFS pathfinding, overlay updates, target lock, and firing |
| `radar.asm` | FPU radar sweep rotation, visibility scanning, interceptor resolution, and wave statistics |
| `rng.asm` | Custom 32-bit Linear Congruential Generator (LCG) |
| `fileio.asm` | Encrypted leaderboard load/save, sorting, callsign search, and profile parsing |

---

## Controls

| Action | Mouse | Keyboard |
| :--- | :--- | :--- |
| Aim Reticle | Move Cursor | `W A S D` / Arrow Keys |
| Fire Interceptor | Left-Click | `SPACE` / `F` |
| Auto-Lock Target | Right-Click | `TAB` / `E` |
| Abort Mission | — | `ESC` |

---

## How to Build & Run

### Prerequisites
- **Visual Studio** (C++ Desktop Development workload with MASM)
- **Irvine32** library configured for 32-bit x86

### Steps
1. Clone this repository and open the `.sln` file in Visual Studio.
2. Ensure the solution configuration is set to **Debug** and **x86**.
3. Go to **Build → Rebuild Solution** (`Ctrl + Alt + F7`).
4. Run without debugging using `Ctrl + F5`.

*(Note: `INCLUDELIB user32.lib` and `INCLUDELIB gdi32.lib` are already declared inside `main.asm`, so no manual linker dependency edits are required.)*

---

## Assembly Concepts Used

- Multi-module architecture (`PUBLIC`, `EXTERNDEF`, `PROTO`, `INVOKE`)
- Win32 API & GDI rendering (`CreateWindowExA`, `WndProc`, `SetTimer`, `BitBlt`, `Polygon`, `Ellipse`)
- x87 FPU instructions (`FLD`, `FMUL`, `FADD`, `FSINCOS`, `FCOMIP`, `FISTP`)
- String primitives (`CLD`, `REP MOVSB`, `REP STOSB`)
- 2D base-index addressing (`row * GRID_W + col`) and scaled-index struct access (`[esi + eax*ENT_SIZE]`)
- Conditional moves (`CMOVL`, `CMOVG`), bit ops, and stack-framed procedures (`LOCAL`, `USES`)
- Algorithms: BFS pathfinding, recursive flood-fill, custom LCG, sorting, searching, and file encryption

---

## Team Members

- **Muhammad Umer Bin Yasin** — `01-134251-069` —
- **Abdul Manan** — `01-134251-003` 

---

## Course & References

- **Course:** CEL324 – Computer Organization & Assembly Language Lab, Department of Computer Science, Bahria University, Islamabad (Fall 2026)
- **References:**
  - Kip R. Irvine, *Assembly Language for x86 Processors* (Irvine32 Library)
  - Microsoft Learn, *Win32 GDI & Windowing API Reference*
