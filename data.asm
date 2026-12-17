; =====================================================================
;  data.asm  -  every global variable of the game lives here (PUBLIC)
; =====================================================================
DATA_MODULE EQU 1                       ; tells defs.inc not to emit EXTERNs
INCLUDE defs.inc

PUBLIC grid, markMap, distMap, ovl, bfsQueue, dRow, dCol
PUBLIC cityCols, towerRow, towerCol, ents, scores, xyPack
PUBLIC typeNames, rankTable, rankBonus, killPts
PUBLIC rngState, gameSeed, score, wave, cityCount, baseHP, ammo, spawnLeft
PUBLIC waveShots, waveHits, tickCount, impacts, curX, curY, scoreCount
PUBLIC rankIdx, lastAcc, statAcc, statAvg10, hStdOut, bytesIO
PUBLIC sweepInt, accInt, maxFuelI, tmpInt, statusPtr
PUBLIC fxTimer, fxRow, fxCol, fxKind, lockIdx
PUBLIC fuel, fuelUsed, sweepAngle, distF, costF, maxFuelF
PUBLIC c100, c10, fuelBase, fuelPerCell, accPerCell, rad2deg, sweepStep, refillF
PUBLIC pilotName, pilotRank, pilotBuf, searchBuf, fileBuf, fileName

.data
; ---- 2D numeric arrays (row-major: index = row*GRID_W + col) ----------
grid        BYTE GRID_SIZE DUP(0)       ; terrain / buildings
markMap     BYTE GRID_SIZE DUP(0)       ; visited marks for the flood fill
distMap     BYTE GRID_SIZE DUP(255)     ; BFS distance field
ovl         BYTE GRID_SIZE DUP(0)       ; radar overlay (visible contacts)
bfsQueue    WORD GRID_SIZE DUP(0)       ; explicit BFS queue (cell indices)

dRow        SBYTE -1, 1, 0, 0           ; 4-neighbour offsets
dCol        SBYTE  0, 0,-1, 1

cityCols    BYTE 3, 8, 15, 20           ; city columns on the ground row
towerRow    BYTE NUM_TOWERS DUP(0)
towerCol    BYTE NUM_TOWERS DUP(0)

; ---- array of structures ----------------------------------------------
ents        ENTITY MAX_ENT DUP(<0,0,0,0,0,0,0,0>)
scores      HISCORE MAX_SCORES DUP(<>)
xyPack      COORDPACK <>

; ---- 2D string arrays (fixed-width rows) -------------------------------
typeNames   BYTE "NONE   ",0             ; 8 bytes per row -> [base + kind*8]
            BYTE "WARHEAD",0
            BYTE "JET    ",0
            BYTE "DRONE  ",0
rankTable   BYTE "LT  ","CAPT","MAJR","COL "   ; 4 bytes per row
rankBonus   DWORD 0, 15, 30, 50         ; extra fuel tank per rank
killPts     DWORD 0, 100, 150, 250      ; score per kind

; ---- scalar game state --------------------------------------------------
rngState    DWORD 12345
gameSeed    DWORD 2026
score       DWORD 0
wave        DWORD 1
cityCount   SDWORD 0
baseHP      SDWORD 3
ammo        SDWORD 0
spawnLeft   SDWORD 0
waveShots   DWORD 0
waveHits    DWORD 0
tickCount   DWORD 0
impacts     DWORD 0
curX        DWORD GRID_W/2
curY        DWORD GRID_H/2
scoreCount  DWORD 0
rankIdx     DWORD 0
lastAcc     DWORD 0
statAcc     DWORD 0
statAvg10   DWORD 0
hStdOut     DWORD 0
bytesIO     DWORD 0
sweepInt    DWORD 0
accInt      DWORD 0
maxFuelI    DWORD 100
tmpInt      DWORD 0
statusPtr   DWORD 0

; ---- visual effects & auto-lock state -----------------------------------
fxTimer     DWORD 0
fxRow       DWORD 0
fxCol       DWORD 0
fxKind      DWORD 0                     ; 1=hit, 2=miss
lockIdx     DWORD 0

; ---- floating-point state and constants (FPU) ---------------------------
fuel        REAL4 100.0
fuelUsed    REAL4 0.0
sweepAngle  REAL4 0.0
distF       REAL4 0.0
costF       REAL4 0.0
maxFuelF    REAL4 100.0
c100        REAL4 100.0
c10         REAL4 10.0
fuelBase    REAL4 1.0
fuelPerCell REAL4 0.20
accPerCell  REAL4 1.8
rad2deg     REAL4 57.29578
sweepStep   REAL4 25.0
refillF     REAL4 50.0

; ---- text buffers ---------------------------------------------------------
pilotName   BYTE "ROOKIE", NAME_LEN-6 DUP(0)
pilotRank   BYTE "LT  ",0
pilotBuf    BYTE 40 DUP(0)
searchBuf   BYTE 16 DUP(0)
fileBuf     BYTE SAVE_SIZE DUP(0)
fileName    BYTE "scores.dat",0

END