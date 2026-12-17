; =====================================================================
;  defs.inc  -  shared constants, STRUCT/UNION types, macros, prototypes
;  Project : Tactical Air Defense & Radar Interceptor (CEL324 COAL Lab)
; =====================================================================
INCLUDE Irvine32.inc
.686                                    ; CMOVcc, FCOMIP need P6 instruction set

; ---------------- debug switch (conditional assembly) ----------------
DEBUG_MODE      = 0                     ; set to 1 to show tick / RNG state on HUD

; ---------------- grid / game constants ------------------------------
GRID_W          = 24
GRID_H          = 12
GRID_SIZE       = GRID_W * GRID_H
BASE_X          = 12                    ; interceptor launcher column
BASE_Y          = GRID_H - 1            ; ground row (launcher + cities)
MAX_ENT         = 16                    ; size of the ENTITY array
NUM_CITIES      = 4
NUM_TOWERS      = 4
MAX_WAVES       = 5
MAX_SCORES      = 5
NAME_LEN        = 12
BLAST_RAD       = 2                     ; flood-fill blast radius (cells)
TOWER_RANGE     = 4                     ; expanded radar tower coverage
SWEEP_WIDTH     = 120                   ; wider 120-degree rotating radar beam
MIN_ACC         = 35                    ; minimum hit chance (%)
TICK_MS         = 1050                  ; balanced enemy movement tick (ms)

; cell types stored in the 2D airspace map
CELL_EMPTY      = 0
CELL_TOWER      = 1
CELL_CITY       = 2
CELL_CRATER     = 3
CELL_BASE       = 4

; entity kinds
ET_NONE         = 0
ET_WARHEAD      = 1
ET_JET          = 2
ET_DRONE        = 3

; bit numbers (for BT / BTS / BTR) and masks (for TEST / AND) in e_flags
FL_ACTIVE       = 0
FL_VISIBLE      = 1
FL_STEALTH      = 2
M_ACTIVE        = 1 SHL FL_ACTIVE
M_VISIBLE       = 1 SHL FL_VISIBLE
M_STEALTH       = 1 SHL FL_STEALTH

; virtual key codes returned in DX by ReadKey
KEY_TAB         = 09h
KEY_LEFT        = 25h
KEY_UP          = 26h
KEY_RIGHT       = 27h
KEY_DOWN        = 28h
KEY_SPACE       = 20h
KEY_ESC         = 1Bh
KEY_A           = 41h
KEY_D           = 44h
KEY_E           = 45h
KEY_F           = 46h
KEY_S           = 53h
KEY_W           = 57h

; LCG constants (Numerical Recipes)
LCG_A           = 1664525
LCG_C           = 1013904223

; save-file layout (plaintext, before XOR/ROL encryption)
SAVE_SIZE       = 112                   ; magic(4)+count(4)+5*20 records+checksum(4)
FB_DATA         = 8
FB_CHK          = 108
MAGIC_VAL       = 41445258h             ; 'XRDA' little-endian
KEY_BYTE        = 5Ah                   ; seed of the rotating key stream

; ---------------- STRUCT / UNION types --------------------------------
ENTITY STRUCT                           ; 8 bytes -> usable with *8 scaling
    e_x         BYTE ?
    e_y         BYTE ?
    e_hp        BYTE ?
    e_speed     BYTE ?
    e_flags     BYTE ?                  ; statusFlags (bit field)
    e_kind      BYTE ?
    e_tx        BYTE ?                  ; target column  (jet: direction)
    e_ty        BYTE ?                  ; target row
ENTITY ENDS

HISCORE STRUCT                          ; 20 bytes
    hs_name     BYTE NAME_LEN DUP(?)
    hs_score    DWORD ?
    hs_wave     DWORD ?
HISCORE ENDS

COORDPACK UNION                         ; one COORD seen as DWORD or 2 WORDs
    dwordVal    DWORD ?
    wordVal     WORD 2 DUP(?)
COORDPACK ENDS

ENT_SIZE        = TYPE ENTITY           ; = 8

; ---------------- macros ----------------------------------------------
mWrite MACRO txt                        ; print a zero-terminated string
    mov edx, OFFSET txt
    call WriteString
ENDM

mColor MACRO fg, bg                     ; set console colour
    mov eax, (fg) + ((bg) SHL 4)
    call SetTextColor
ENDM

mNum MACRO var                          ; print an unsigned variable
    mov eax, var
    call WriteDec
ENDM

; ---------------- procedure prototypes (for INVOKE) ---------------------
; rng.asm
LcgSeed         PROTO, seedVal:DWORD
LcgNext         PROTO
LcgRange        PROTO, limit:DWORD
; grid.asm
GridClear       PROTO
GridGenerate    PROTO
Detonate        PROTO, row:DWORD, col:DWORD
FloodBlast      PROTO, row:SDWORD, col:SDWORD, rad:SDWORD
BfsDistField    PROTO, tRow:DWORD, tCol:DWORD
BestStep        PROTO, row:DWORD, col:DWORD
PickCity        PROTO
; entity.asm
EntClearAll     PROTO
EntSpawn        PROTO
EntUpdateAll    PROTO
StepEntity      PROTO, i:DWORD
EntFindAt       PROTO, row:DWORD, col:DWORD
EntFindLock     PROTO, row:DWORD, col:DWORD
EntNextTarget   PROTO
EntDamage       PROTO, idx:DWORD
EntCount        PROTO
EntBuildOverlay PROTO
; radar.asm
RadarAdvance    PROTO
RadarScan       PROTO
NearTower       PROTO, px:DWORD, py:DWORD
BearingDeg      PROTO, px:DWORD, py:DWORD
CalcDist        PROTO
FireInterceptor PROTO
WaveStats       PROTO
; fileio.asm
ParsePilot      PROTO
UpperStr        PROTO, pStr:DWORD
Checksum        PROTO, pBuf:DWORD, n:DWORD
CryptBuf        PROTO, pBuf:DWORD, len:DWORD, mode:DWORD
SaveScores      PROTO
LoadScores      PROTO
AddScore        PROTO, finalScore:DWORD, finalWave:DWORD
SortScores      PROTO
SearchPilot     PROTO, pName:DWORD

; ---------------- shared data (defined once in data.asm) -----------------
IFNDEF DATA_MODULE
EXTERN grid:BYTE
EXTERN markMap:BYTE
EXTERN distMap:BYTE
EXTERN ovl:BYTE
EXTERN bfsQueue:WORD
EXTERN dRow:SBYTE
EXTERN dCol:SBYTE
EXTERN cityCols:BYTE
EXTERN towerRow:BYTE
EXTERN towerCol:BYTE
EXTERN ents:ENTITY
EXTERN scores:HISCORE
EXTERN xyPack:COORDPACK
EXTERN typeNames:BYTE
EXTERN rankTable:BYTE
EXTERN rankBonus:DWORD
EXTERN killPts:DWORD
EXTERN rngState:DWORD
EXTERN gameSeed:DWORD
EXTERN score:DWORD
EXTERN wave:DWORD
EXTERN cityCount:SDWORD
EXTERN baseHP:SDWORD
EXTERN ammo:SDWORD
EXTERN spawnLeft:SDWORD
EXTERN waveShots:DWORD
EXTERN waveHits:DWORD
EXTERN tickCount:DWORD
EXTERN impacts:DWORD
EXTERN curX:DWORD
EXTERN curY:DWORD
EXTERN scoreCount:DWORD
EXTERN rankIdx:DWORD
EXTERN lastAcc:DWORD
EXTERN statAcc:DWORD
EXTERN statAvg10:DWORD
EXTERN hStdOut:DWORD
EXTERN bytesIO:DWORD
EXTERN sweepInt:DWORD
EXTERN accInt:DWORD
EXTERN maxFuelI:DWORD
EXTERN tmpInt:DWORD
EXTERN statusPtr:DWORD
EXTERN fxTimer:DWORD
EXTERN fxRow:DWORD
EXTERN fxCol:DWORD
EXTERN fxKind:DWORD
EXTERN lockIdx:DWORD
EXTERN fuel:REAL4
EXTERN fuelUsed:REAL4
EXTERN sweepAngle:REAL4
EXTERN distF:REAL4
EXTERN costF:REAL4
EXTERN maxFuelF:REAL4
EXTERN c100:REAL4
EXTERN c10:REAL4
EXTERN fuelBase:REAL4
EXTERN fuelPerCell:REAL4
EXTERN accPerCell:REAL4
EXTERN rad2deg:REAL4
EXTERN sweepStep:REAL4
EXTERN refillF:REAL4
EXTERN pilotName:BYTE
EXTERN pilotRank:BYTE
EXTERN pilotBuf:BYTE
EXTERN searchBuf:BYTE
EXTERN fileBuf:BYTE
EXTERN fileName:BYTE
ENDIF