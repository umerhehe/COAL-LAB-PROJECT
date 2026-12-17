; =====================================================================
;  TACTICAL AIR DEFENSE & RADAR INTERCEPTOR  (Win32 GDI Graphical UI)
;  Course     : CEL324 - Computer Organization and Assembly Language Lab
;  University : Bahria University, Islamabad  (BSCS 4A / 4B, Fall 2026)
;  Members    : MUHAMMAD UMER BIN YASIN - 01-134251-069
;  Tools      : Visual Studio + MASM32 + Irvine32 + Win32 GDI (32-bit x86)
;
;  main.asm   : Win32 window creation, WndProc event loop, double-buffered
;               2D GDI radar renderer, mouse/keyboard input, HUD & menus
;  Other files: data.asm  grid.asm  entity.asm  radar.asm  rng.asm
;               fileio.asm  defs.inc
; =====================================================================
INCLUDE defs.inc
INCLUDELIB user32.lib
INCLUDELIB gdi32.lib

PUBLIC main

; ---------------- Win32 API Imports -----------------------------------
EXTERNDEF STDCALL GetModuleHandleA@4:PROC
EXTERNDEF STDCALL LoadCursorA@8:PROC
EXTERNDEF STDCALL RegisterClassA@4:PROC
EXTERNDEF STDCALL CreateWindowExA@48:PROC
EXTERNDEF STDCALL ShowWindow@8:PROC
EXTERNDEF STDCALL UpdateWindow@4:PROC
EXTERNDEF STDCALL GetMessageA@16:PROC
EXTERNDEF STDCALL TranslateMessage@4:PROC
EXTERNDEF STDCALL DispatchMessageA@4:PROC
EXTERNDEF STDCALL PostQuitMessage@4:PROC
EXTERNDEF STDCALL DefWindowProcA@16:PROC
EXTERNDEF STDCALL BeginPaint@8:PROC
EXTERNDEF STDCALL EndPaint@8:PROC
EXTERNDEF STDCALL InvalidateRect@12:PROC
EXTERNDEF STDCALL SetTimer@16:PROC
EXTERNDEF STDCALL KillTimer@8:PROC
EXTERNDEF STDCALL CreateCompatibleDC@4:PROC
EXTERNDEF STDCALL CreateCompatibleBitmap@12:PROC
EXTERNDEF STDCALL SelectObject@8:PROC
EXTERNDEF STDCALL DeleteObject@4:PROC
EXTERNDEF STDCALL DeleteDC@4:PROC
EXTERNDEF STDCALL BitBlt@36:PROC
EXTERNDEF STDCALL CreateSolidBrush@4:PROC
EXTERNDEF STDCALL CreatePen@12:PROC
EXTERNDEF STDCALL FillRect@12:PROC
EXTERNDEF STDCALL Rectangle@20:PROC
EXTERNDEF STDCALL Ellipse@20:PROC
EXTERNDEF STDCALL MoveToEx@16:PROC
EXTERNDEF STDCALL LineTo@12:PROC
EXTERNDEF STDCALL Polygon@12:PROC
EXTERNDEF STDCALL SetBkMode@8:PROC
EXTERNDEF STDCALL SetTextColor@8:PROC
EXTERNDEF STDCALL TextOutA@20:PROC
EXTERNDEF STDCALL CreateFontA@56:PROC
EXTERNDEF C       wsprintfA:PROC

; ---------------- Win32 Constants & Layout ----------------------------
WIN_W           = 960
WIN_H           = 650
CLIENT_W        = 944
CLIENT_H        = 612

; Radar viewport geometry (24 x 12 grid)
RAD_X           = 24
RAD_Y           = 108
CELL_W          = 28
CELL_H          = 36
RAD_W           = GRID_W * CELL_W       ; 672 px
RAD_H           = GRID_H * CELL_H       ; 432 px

; Window messages & styles
WS_OVERLAPPED   = 00000000h
WS_CAPTION      = 00C00000h
WS_SYSMENU      = 00080000h
WS_MINIMIZEBOX  = 00020000h
WS_VISIBLE      = 10000000h
WIN_STYLE       = WS_OVERLAPPED OR WS_CAPTION OR WS_SYSMENU OR WS_MINIMIZEBOX OR WS_VISIBLE

WM_DESTROY      = 0002h
WM_PAINT        = 000Fh
WM_KEYDOWN      = 0100h
WM_CHAR         = 0102h
WM_TIMER        = 0113h
WM_LBUTTONDOWN  = 0201h
WM_RBUTTONDOWN  = 0204h
WM_MOUSEMOVE    = 0200h

IDC_CROSS       = 32515
SW_SHOWNORMAL   = 1
SRCCOPY         = 00CC0020h
TRANSPARENT     = 1
PS_SOLID        = 0
TIMER_ID        = 1
FRAME_MS        = 35

; UI Screens
ST_MENU         = 0
ST_PLAY         = 1
ST_INPUT        = 2
ST_SCORES       = 3
ST_HELP         = 4
ST_SUMMARY      = 5
ST_END          = 6

; Input modes
INP_PROFILE     = 1
INP_SEARCH      = 2
INP_SEED        = 3

; ---------------- Custom Win32 Structs (collision-free) ---------------
GUI_WNDCLASS STRUCT
    style           DWORD ?
    lpfnWndProc     DWORD ?
    cbClsExtra      DWORD ?
    cbWndExtra      DWORD ?
    hInstance       DWORD ?
    hIcon           DWORD ?
    hCursor         DWORD ?
    hbrBackground   DWORD ?
    lpszMenuName    DWORD ?
    lpszClassName   DWORD ?
GUI_WNDCLASS ENDS

GUI_MSG STRUCT
    hwnd            DWORD ?
    message         DWORD ?
    wParam          DWORD ?
    lParam          DWORD ?
    time            DWORD ?
    ptX             DWORD ?
    ptY             DWORD ?
GUI_MSG ENDS

GUI_RECT STRUCT
    left            DWORD ?
    top             DWORD ?
    right           DWORD ?
    bottom          DWORD ?
GUI_RECT ENDS

GUI_POINT STRUCT
    x               DWORD ?
    y               DWORD ?
GUI_POINT ENDS

; ---------------- Local Prototypes ------------------------------------
WndProc         PROTO STDCALL :DWORD, :DWORD, :DWORD, :DWORD
RenderAll       PROTO :DWORD
DrawMenuScreen  PROTO :DWORD
DrawPlayScreen  PROTO :DWORD
DrawInputScreen PROTO :DWORD
DrawScoreScreen PROTO :DWORD
DrawHelpScreen  PROTO :DWORD
DrawSumScreen   PROTO :DWORD
DrawEndScreen   PROTO :DWORD
FillBox         PROTO :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD
DrawTextStr     PROTO :DWORD, :DWORD, :DWORD, :DWORD, :DWORD, :DWORD
StrLenA         PROTO :DWORD
StartMissionGui PROTO
StartWaveGui    PROTO
StepSimGui      PROTO
HandleMenuClick PROTO :DWORD, :DWORD
SubmitInputGui  PROTO

.data
szClassName     BYTE "AirDefenseGDIWndClass",0
szWinTitle      BYTE "Tactical Air Defense & Radar Interceptor  [CEL-324]",0
szFontMain      BYTE "Consolas",0
szFontTitle     BYTE "Segoe UI",0

wc              GUI_WNDCLASS <>
msg             GUI_MSG <>
psBuf           BYTE 72 DUP(0)
rcTmp           GUI_RECT <>
polyPts         GUI_POINT 4 DUP(<0,0>)

hMainWnd        DWORD 0
hFontBig        DWORD 0
hFontMed        DWORD 0
hFontSm         DWORD 0

uiState         DWORD ST_MENU
inputMode       DWORD 0
inputBuf        BYTE 40 DUP(0)
inputLen        DWORD 0
lastTickGui     DWORD 0
endWon          DWORD 0
searchResultIdx SDWORD -2

deg2rad         REAL4 0.017453292
radSin          REAL4 0.0
radCos          REAL4 0.0
sweepLenF       REAL4 360.0

; ---------------- Format Strings --------------------------------------
fmtHudTop       BYTE "WAVE %d / 5    |    SCORE: %d    |    PILOT: %s [%s]    |    SEED: %u",0
fmtHudSub       BYTE "CITIES: %d / 4      BASE HP: %d / 3      INBOUND: %d      AMMO: %d      LAST ACC: %d%%",0
fmtFuel         BYTE "FUEL: %d / %d",0
fmtRadar        BYTE "BEAM: %d-%d deg",0
fmtCursor       BYTE "RETICLE (%d, %d)  LOCK: %s  [HP %d]",0
fmtCursorNone   BYTE "RETICLE (%d, %d)  LOCK: NONE  (Click enemy or press TAB)",0
fmtMenuPilot    BYTE "ACTIVE PILOT: %s [%s]   |   WAVE SEED: %u",0
fmtScoreRow     BYTE "#%d    %-12s      SCORE: %-8d      WAVE: %d",0
fmtSum1         BYTE "Interceptors Fired : %d",0
fmtSum2         BYTE "Direct Hits        : %d   (Accuracy: %d%%)",0
fmtSum3         BYTE "Fuel Remaining     : %d   (Avg/Shot: %d.%d)",0
fmtSum4         BYTE "Defence Bonus      : +%d pts",0
fmtSum5         BYTE "Total Score        : %d pts",0
fmtFinal        BYTE "FINAL SCORE: %d",0
fmtSeedOk       BYTE "Seed set to %u",0
fmtFound        BYTE "Found %s at Leaderboard Rank #%d!",0
fmtNotFound     BYTE "%s is not on the leaderboard.",0
fmtBuf          BYTE 160 DUP(0)

; ---------------- Static UI Strings -----------------------------------
sBanner         BYTE "TACTICAL AIR DEFENSE & RADAR INTERCEPTOR",0
sSubBanner      BYTE "NORAD SECTOR-07  //  WIN32 GDI TACTICAL COMMAND",0
sCtrlBar        BYTE "[Mouse Move] Aim   [Left-Click / SPACE] Fire   [Right-Click / TAB] Auto-Lock   [ESC] Abort",0

sBtn1           BYTE "[1]  START MISSION",0
sBtn2           BYTE "[2]  PILOT PROFILE  (CALLSIGN:RANK)",0
sBtn3           BYTE "[3]  HIGH SCORES    (ENCRYPTED LEADERBOARD)",0
sBtn4           BYTE "[4]  SEARCH PILOT   (LEADERBOARD LOOKUP)",0
sBtn5           BYTE "[5]  SET WAVE SEED  (DETERMINISTIC REPLAY)",0
sBtn6           BYTE "[6]  HOW TO PLAY    (TACTICAL BRIEFING)",0
sBtn0           BYTE "[0]  EXIT SYSTEM",0
sMenuHint       BYTE "Click any button above or press keys 1 - 6 on your keyboard",0

sLegTitle       BYTE "TACTICAL LEGEND",0
sLeg1           BYTE "Warhead  (1 HP, straight)",0
sLeg2           BYTE "Jet      (2 HP, zig-zag)",0
sLeg3           BYTE "Drone    (Stealth, BFS)",0
sLeg4           BYTE "Radar Tower (4-cell scan)",0
sLeg5           BYTE "City     (Defend!)",0
sLeg6           BYTE "Interceptor Launcher",0
sLeg7           BYTE "Blast Crater",0
sLegTipA        BYTE "Left-Click directly on",0
sLegTipB        BYTE "targets to fire lasers!",0

sInpProfTitle   BYTE "PILOT PROFILE CONFIGURATION",0
sInpProfDesc    BYTE "Enter CALLSIGN:RANK  (Valid ranks: LT, CAPT, MAJR, COL)  -  Example: UMER:COL",0
sInpSrchTitle   BYTE "LEADERBOARD PILOT SEARCH",0
sInpSrchDesc    BYTE "Enter pilot callsign to search in encrypted high scores:",0
sInpSeedTitle   BYTE "DETERMINISTIC WAVE SEED",0
sInpSeedDesc    BYTE "Enter numeric seed (1..4294967295, or 0 for random clock seed):",0
sInpFooter      BYTE "Type text above, then press [ENTER] to confirm or [ESC] to cancel.",0

sScrTitle       BYTE "ENCRYPTED HIGH SCORES LEADERBOARD",0
sScrEmpty       BYTE "No mission records saved yet. Complete a mission to rank!",0
sBackHint       BYTE "Click anywhere or press [ENTER] / [ESC] to continue...",0

sHlpTitle       BYTE "TACTICAL BRIEFING - HOW TO PLAY",0
sHlp1           BYTE "1. Defend the 4 green cities and your central gold launcher at the bottom.",0
sHlp2           BYTE "2. Move the crosshair with your MOUSE (or WASD/Arrows) and LEFT-CLICK to fire.",0
sHlp3           BYTE "3. Right-Click (or press TAB) to snap your targeting lock onto visible enemies.",0
sHlp4           BYTE "4. Firing has a 3x3 proximity lock zone around your reticle for fast jets.",0
sHlp5           BYTE "5. Radar Towers reveal ALL enemies (including stealth drones) within 4 cells.",0
sHlp6           BYTE "6. Ground impacts trigger a recursive flood-fill blast that destroys cities.",0
sHlp7           BYTE "7. Higher pilot ranks (CAPT, MAJR, COL) grant larger fuel tanks.",0

sSumTitle       BYTE "WAVE CLEARED  -  SECTOR SECURE",0
sWinTitle       BYTE "VICTORY  -  ALL 5 WAVES REPELLED!",0
sLoseTitle      BYTE "MISSION FAILED  -  AIRSPACE OVERRUN",0
sAbortTitle     BYTE "MISSION ABORTED BY COMMANDER",0

msgReadyGui     BYTE "Radar online. Aim with mouse and Left-Click (or SPACE) to fire!",0
msgLockedGui    BYTE "TARGET LOCKED! Left-Click or press SPACE to launch interceptor.",0
msgNoLockGui    BYTE "No visible radar contacts right now - wait for radar sweep.",0
msgNoContGui    BYTE "NO RADAR CONTACT near reticle - interceptor wasted!",0
msgKillGui      BYTE "SPLASH! Hostile target destroyed!",0
msgDmgGui       BYTE "DIRECT HIT - target damaged, still airborne!",0
msgMissGui      BYTE "Interceptor MISSED target!",0
msgNoFuelGui    BYTE "INSUFFICIENT FUEL for that distance!",0
msgNoAmmoGui    BYTE "OUT OF INTERCEPTORS!",0
msgImpGui       BYTE "!! GROUND IMPACT - flood-fill blast spreading !!",0
msgTblGui       DWORD OFFSET msgNoContGui, OFFSET msgKillGui, OFFSET msgDmgGui
                DWORD OFFSET msgMissGui, OFFSET msgNoFuelGui, OFFSET msgNoAmmoGui

defNameGui      BYTE "ROOKIE", NAME_LEN-6 DUP(0)
defRankGui      BYTE "LT  ",0

.code
;=====================================================================
; Utility Helpers
;=====================================================================
StrLenA PROC USES esi, pStr:DWORD
    mov  esi, pStr
    xor  eax, eax
sl_loop:
    cmp  BYTE PTR [esi + eax], 0
    je   sl_done
    inc  eax
    jmp  sl_loop
sl_done:
    ret
StrLenA ENDP

FillBox PROC USES eax ecx, hdc:DWORD, x1:DWORD, y1:DWORD, x2:DWORD, y2:DWORD, colorRef:DWORD
    LOCAL hBrush:DWORD
    mov  eax, x1
    mov  rcTmp.left, eax
    mov  eax, y1
    mov  rcTmp.top, eax
    mov  eax, x2
    mov  rcTmp.right, eax
    mov  eax, y2
    mov  rcTmp.bottom, eax

    push colorRef
    call CreateSolidBrush@4
    mov  hBrush, eax

    push hBrush
    push OFFSET rcTmp
    push hdc
    call FillRect@12

    push hBrush
    call DeleteObject@4
    ret
FillBox ENDP

DrawTextStr PROC USES eax ecx, hdc:DWORD, x:DWORD, y:DWORD, pStr:DWORD, colorRef:DWORD, hFont:DWORD
    LOCAL hOldF:DWORD, slen:DWORD
    push hFont
    push hdc
    call SelectObject@8
    mov  hOldF, eax

    push colorRef
    push hdc
    call SetTextColor@8

    INVOKE StrLenA, pStr
    mov  slen, eax

    push slen
    push pStr
    push y
    push x
    push hdc
    call TextOutA@20

    push hOldF
    push hdc
    call SelectObject@8
    ret
DrawTextStr ENDP

ResetPilotGui PROC USES ecx esi edi
    cld
    mov  esi, OFFSET defNameGui
    mov  edi, OFFSET pilotName
    mov  ecx, NAME_LEN
    rep  movsb
    mov  esi, OFFSET defRankGui
    mov  edi, OFFSET pilotRank
    mov  ecx, 5
    rep  movsb
    mov  rankIdx, 0
    ret
ResetPilotGui ENDP

;=====================================================================
; Mission & Simulation Control
;=====================================================================
StartWaveGui PROC USES eax ecx edx
    mov  eax, wave
    mov  ecx, 09E3779B1h
    mul  ecx
    xor  eax, gameSeed
    INVOKE LcgSeed, eax
    call GridGenerate
    call EntClearAll

    mov  eax, wave
    shl  eax, 1
    add  eax, 4
    mov  spawnLeft, eax
    shl  eax, 1
    add  eax, 8
    mov  ammo, eax

    cmp  wave, 1
    je   swg_nofuel
    fld  fuel
    fadd refillF
    fld  maxFuelF
    fcomip st(0), st(1)
    fstp fuel
    jnb  swg_nofuel
    fld  maxFuelF
    fstp fuel
swg_nofuel:
    fldz
    fstp fuelUsed
    fldz
    fstp sweepAngle
    mov  waveShots, 0
    mov  waveHits, 0
    mov  tickCount, 0
    mov  impacts, 0
    mov  lastAcc, 0
    mov  fxTimer, 0
    mov  lockIdx, 0
    mov  curX, GRID_W / 2
    mov  curY, GRID_H / 2
    mov  statusPtr, OFFSET msgReadyGui
    call RadarScan
    ret
StartWaveGui ENDP

StartMissionGui PROC USES eax
    mov  score, 0
    mov  wave, 1
    mov  baseHP, 3
    mov  eax, rankIdx
    mov  eax, rankBonus[eax*4]
    add  eax, 100
    mov  maxFuelI, eax
    fild maxFuelI
    fstp maxFuelF
    fild maxFuelI
    fstp fuel
    call StartWaveGui
    INVOKE GetTickCount
    mov  lastTickGui, eax
    mov  uiState, ST_PLAY
    ret
StartMissionGui ENDP

StepSimGui PROC USES ebx ecx
    inc  tickCount
    call RadarAdvance
    test tickCount, 1
    jnz  ssg_nospawn
    cmp  spawnLeft, 0
    jle  ssg_nospawn
    call EntSpawn
    test eax, eax
    jz   ssg_nospawn
    dec  spawnLeft
ssg_nospawn:
    call EntUpdateAll
    call RadarScan
    cmp  impacts, 0
    je   ssg_noimp
    mov  statusPtr, OFFSET msgImpGui
ssg_noimp:
    cmp  cityCount, 0
    jle  ssg_lost
    cmp  baseHP, 0
    jle  ssg_lost
    cmp  spawnLeft, 0
    sete bl
    call EntCount
    cmp  eax, 0
    sete cl
    and  bl, cl
    jz   ssg_cont
    ; Wave cleared
    call WaveStats
    mov  eax, baseHP
    imul eax, eax, 300
    mov  ebx, cityCount
    imul ebx, ebx, 200
    add  eax, ebx
    add  score, eax
    mov  uiState, ST_SUMMARY
    ret
ssg_lost:
    mov  endWon, 0
    INVOKE AddScore, score, wave
    call SaveScores
    mov  uiState, ST_END
    ret
ssg_cont:
    ret
StepSimGui ENDP

;=====================================================================
; GDI Drawing Routines
;=====================================================================
DrawPlayScreen PROC USES eax ebx ecx edx esi edi, hdc:DWORD
    LOCAL gRow:DWORD, gCol:DWORD, x1:DWORD, y1:DWORD, x2:DWORD, y2:DWORD
    LOCAL cxPos:DWORD, cyPos:DWORD, hPen:DWORD, hBrush:DWORD, hOldP:DWORD, hOldB:DWORD
    LOCAL lx:DWORD, ly:DWORD, tx:DWORD, ty:DWORD

    ; ---- Top HUD Bar -----------------------------------------------
    INVOKE FillBox, hdc, 16, 12, 928, 96, 00241810h
    fld  fuel
    fistp tmpInt

    push gameSeed
    push OFFSET pilotRank
    push OFFSET pilotName
    push score
    push wave
    push OFFSET fmtHudTop
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 28
    INVOKE DrawTextStr, hdc, 28, 20, OFFSET fmtBuf, 00FFF060h, hFontMed

    call EntCount
    add  eax, spawnLeft
    push lastAcc
    push ammo
    push eax
    push baseHP
    push cityCount
    push OFFSET fmtHudSub
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 28
    INVOKE DrawTextStr, hdc, 28, 46, OFFSET fmtBuf, 00E0E8F0h, hFontSm

    ; Fuel bar + Beam angle
    push maxFuelI
    push tmpInt
    push OFFSET fmtFuel
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 16
    INVOKE DrawTextStr, hdc, 28, 70, OFFSET fmtBuf, 0088FF44h, hFontSm

    ; Fuel visual bar (x=185..385, y=71..87)
    INVOKE FillBox, hdc, 185, 71, 385, 87, 00182218h
    mov  eax, tmpInt
    imul eax, 200
    xor  edx, edx
    mov  ecx, maxFuelI
    cmp  ecx, 0
    jle  dps_nobar
    div  ecx
    cmp  eax, 200
    jbe  dps_barok
    mov  eax, 200
dps_barok:
    add  eax, 185
    INVOKE FillBox, hdc, 185, 71, eax, 87, 0066EE22h
dps_nobar:
    fld  sweepAngle
    fistp tmpInt
    mov  eax, tmpInt
    add  eax, SWEEP_WIDTH
    push eax
    push tmpInt
    push OFFSET fmtRadar
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 16
    INVOKE DrawTextStr, hdc, 415, 70, OFFSET fmtBuf, 00FFCC33h, hFontSm

    ; ---- Radar Viewport Background & Grid --------------------------
    INVOKE FillBox, hdc, RAD_X - 2, RAD_Y - 2, RAD_X + RAD_W + 2, RAD_Y + RAD_H + 2, 00382818h
    INVOKE FillBox, hdc, RAD_X, RAD_Y, RAD_X + RAD_W, RAD_Y + RAD_H, 00161409h

    push 00282412h
    push 1
    push PS_SOLID
    call CreatePen@12
    mov  hPen, eax
    push hPen
    push hdc
    call SelectObject@8
    mov  hOldP, eax

    ; Vertical grid lines
    mov  gCol, 1
dps_vgrid:
    mov  eax, gCol
    imul eax, CELL_W
    add  eax, RAD_X
    mov  x1, eax
    push 0
    push RAD_Y
    push x1
    push hdc
    call MoveToEx@16
    push RAD_Y + RAD_H
    push x1
    push hdc
    call LineTo@12
    inc  gCol
    cmp  gCol, GRID_W
    jb   dps_vgrid

    ; Horizontal grid lines
    mov  gRow, 1
dps_hgrid:
    mov  eax, gRow
    imul eax, CELL_H
    add  eax, RAD_Y
    mov  y1, eax
    push 0
    push y1
    push RAD_X
    push hdc
    call MoveToEx@16
    push y1
    push RAD_X + RAD_W
    push hdc
    call LineTo@12
    inc  gRow
    cmp  gRow, GRID_H
    jb   dps_hgrid

    push hOldP
    push hdc
    call SelectObject@8
    push hPen
    call DeleteObject@4

    ; ---- Rotating Radar Sweep Line (FPU FSINCOS) -------------------
    mov  eax, BASE_X
    imul eax, CELL_W
    add  eax, RAD_X + CELL_W / 2
    mov  lx, eax
    mov  eax, BASE_Y
    imul eax, CELL_H
    add  eax, RAD_Y + CELL_H / 2
    mov  ly, eax

    fld  sweepAngle
    fmul deg2rad
    fsincos                             ; ST0 = cos, ST1 = sin
    fmul sweepLenF
    fistp tmpInt                        ; dx = cos * 360
    mov  eax, lx
    add  eax, tmpInt
    cmp  eax, RAD_X
    jge  dps_sx1
    mov  eax, RAD_X
dps_sx1:
    cmp  eax, RAD_X + RAD_W
    jle  dps_sx2
    mov  eax, RAD_X + RAD_W
dps_sx2:
    mov  tx, eax

    fmul sweepLenF
    fistp tmpInt                        ; dy = sin * 360
    mov  eax, ly
    sub  eax, tmpInt
    cmp  eax, RAD_Y
    jge  dps_sy1
    mov  eax, RAD_Y
dps_sy1:
    cmp  eax, RAD_Y + RAD_H
    jle  dps_sy2
    mov  eax, RAD_Y + RAD_H
dps_sy2:
    mov  ty, eax

    push 00554415h
    push 2
    push PS_SOLID
    call CreatePen@12
    mov  hPen, eax
    push hPen
    push hdc
    call SelectObject@8
    mov  hOldP, eax

    push 0
    push ly
    push lx
    push hdc
    call MoveToEx@16
    push ty
    push tx
    push hdc
    call LineTo@12

    push hOldP
    push hdc
    call SelectObject@8
    push hPen
    call DeleteObject@4

    ; ---- Terrain & Entities Loop -----------------------------------
    call EntBuildOverlay
    mov  gRow, 0
dps_row:
    mov  gCol, 0
dps_col:
    mov  eax, gCol
    imul eax, CELL_W
    add  eax, RAD_X
    mov  x1, eax
    add  eax, CELL_W
    mov  x2, eax

    mov  eax, gRow
    imul eax, CELL_H
    add  eax, RAD_Y
    mov  y1, eax
    add  eax, CELL_H
    mov  y2, eax

    mov  esi, gRow
    imul esi, GRID_W
    add  esi, gCol

    ; Draw terrain cell first
    movzx ebx, BYTE PTR grid[esi]
    cmp  ebx, CELL_TOWER
    je   dps_tower
    cmp  ebx, CELL_CITY
    je   dps_city
    cmp  ebx, CELL_CRATER
    je   dps_crater
    cmp  ebx, CELL_BASE
    je   dps_base
    jmp  dps_check_ent

dps_tower:
    mov  eax, x1
    add  eax, 7
    mov  ebx, y1
    add  ebx, 9
    mov  ecx, x2
    sub  ecx, 7
    mov  edx, y2
    sub  edx, 9
    INVOKE FillBox, hdc, eax, ebx, ecx, edx, 00E5C820h
    jmp  dps_check_ent

dps_city:
    mov  eax, x1
    add  eax, 3
    mov  ebx, y1
    add  ebx, 10
    mov  ecx, x2
    sub  ecx, 3
    mov  edx, y2
    sub  edx, 3
    INVOKE FillBox, hdc, eax, ebx, ecx, edx, 0066EE22h
    mov  eax, x1
    add  eax, 8
    mov  ebx, y1
    add  ebx, 4
    mov  ecx, x2
    sub  ecx, 8
    mov  edx, y1
    add  edx, 12
    INVOKE FillBox, hdc, eax, ebx, ecx, edx, 0088FF55h
    jmp  dps_check_ent

dps_crater:
    mov  eax, x1
    add  eax, 5
    mov  ebx, y1
    add  ebx, 16
    mov  ecx, x2
    sub  ecx, 5
    mov  edx, y2
    sub  edx, 4
    INVOKE FillBox, hdc, eax, ebx, ecx, edx, 00222266h
    jmp  dps_check_ent

dps_base:
    mov  eax, x1
    add  eax, 3
    mov  ebx, y1
    add  ebx, 8
    mov  ecx, x2
    sub  ecx, 3
    mov  edx, y2
    sub  edx, 3
    INVOKE FillBox, hdc, eax, ebx, ecx, edx, 0033CCFFh

dps_check_ent:
    movzx ebx, BYTE PTR ovl[esi]
    test ebx, ebx
    jz   dps_next_cell

    ; Center of cell
    mov  eax, x1
    add  eax, CELL_W / 2
    mov  cxPos, eax
    mov  eax, y1
    add  eax, CELL_H / 2
    mov  cyPos, eax

    cmp  ebx, ET_WARHEAD
    je   dps_warhead
    cmp  ebx, ET_JET
    je   dps_jet
    jmp  dps_drone

dps_warhead:
    ; Downward crimson triangle
    mov  eax, cxPos
    sub  eax, 8
    mov  polyPts[0].x, eax
    mov  eax, cyPos
    sub  eax, 8
    mov  polyPts[0].y, eax

    mov  eax, cxPos
    add  eax, 8
    mov  polyPts[8].x, eax
    mov  eax, cyPos
    sub  eax, 8
    mov  polyPts[8].y, eax

    mov  eax, cxPos
    mov  polyPts[16].x, eax
    mov  eax, cyPos
    add  eax, 10
    mov  polyPts[16].y, eax

    push 004433FFh
    call CreateSolidBrush@4
    mov  hBrush, eax
    push hBrush
    push hdc
    call SelectObject@8
    mov  hOldB, eax
    push 3
    push OFFSET polyPts
    push hdc
    call Polygon@12
    push hOldB
    push hdc
    call SelectObject@8
    push hBrush
    call DeleteObject@4
    jmp  dps_next_cell

dps_jet:
    ; Amber/gold diamond fighter
    mov  eax, cxPos
    mov  polyPts[0].x, eax
    mov  eax, cyPos
    sub  eax, 10
    mov  polyPts[0].y, eax

    mov  eax, cxPos
    add  eax, 10
    mov  polyPts[8].x, eax
    mov  eax, cyPos
    mov  polyPts[8].y, eax

    mov  eax, cxPos
    mov  polyPts[16].x, eax
    mov  eax, cyPos
    add  eax, 10
    mov  polyPts[16].y, eax

    mov  eax, cxPos
    sub  eax, 10
    mov  polyPts[24].x, eax
    mov  eax, cyPos
    mov  polyPts[24].y, eax

    push 0022D6FFh
    call CreateSolidBrush@4
    mov  hBrush, eax
    push hBrush
    push hdc
    call SelectObject@8
    mov  hOldB, eax
    push 4
    push OFFSET polyPts
    push hdc
    call Polygon@12
    push hOldB
    push hdc
    call SelectObject@8
    push hBrush
    call DeleteObject@4
    jmp  dps_next_cell

dps_drone:
    ; Magenta stealth diamond
    mov  eax, cxPos
    sub  eax, 7
    mov  ebx, cyPos
    sub  ebx, 7
    mov  ecx, cxPos
    add  ecx, 7
    mov  edx, cyPos
    add  edx, 7
    INVOKE FillBox, hdc, eax, ebx, ecx, edx, 00F900D5h

dps_next_cell:
    inc  gCol
    cmp  gCol, GRID_W
    jb   dps_col
    inc  gRow
    cmp  gRow, GRID_H
    jb   dps_row

    ; ---- Targeting Reticle Box -------------------------------------
    mov  eax, curX
    imul eax, CELL_W
    add  eax, RAD_X
    mov  x1, eax
    mov  eax, curY
    imul eax, CELL_H
    add  eax, RAD_Y
    mov  y1, eax

    INVOKE EntFindLock, curY, curX
    cmp  eax, -1
    jne  dps_lock_col
    push 00FFE500h                      ; cyan crosshair when unlocked
    jmp  dps_draw_ret
dps_lock_col:
    push 004433FFh                      ; bright red crosshair when locked!
dps_draw_ret:
    push 2
    push PS_SOLID
    call CreatePen@12
    mov  hPen, eax
    push hPen
    push hdc
    call SelectObject@8
    mov  hOldP, eax

    ; Top-left to Top-right, Bottom-right, Bottom-left, Top-left
    push 0
    push y1
    push x1
    push hdc
    call MoveToEx@16
    mov  eax, x1
    add  eax, CELL_W
    push y1
    push eax
    push hdc
    call LineTo@12
    mov  eax, x1
    add  eax, CELL_W
    mov  ebx, y1
    add  ebx, CELL_H
    push ebx
    push eax
    push hdc
    call LineTo@12
    mov  ebx, y1
    add  ebx, CELL_H
    push ebx
    push x1
    push hdc
    call LineTo@12
    push y1
    push x1
    push hdc
    call LineTo@12

    push hOldP
    push hdc
    call SelectObject@8
    push hPen
    call DeleteObject@4

    ; ---- Laser Beam & Explosion Visual FX --------------------------
    cmp  fxTimer, 0
    jle  dps_legend
    mov  eax, fxCol
    imul eax, CELL_W
    add  eax, RAD_X + CELL_W / 2
    mov  tx, eax
    mov  eax, fxRow
    imul eax, CELL_H
    add  eax, RAD_Y + CELL_H / 2
    mov  ty, eax

    push 00FFF040h
    push 3
    push PS_SOLID
    call CreatePen@12
    mov  hPen, eax
    push hPen
    push hdc
    call SelectObject@8
    mov  hOldP, eax

    push 0
    push ly
    push lx
    push hdc
    call MoveToEx@16
    push ty
    push tx
    push hdc
    call LineTo@12

    push hOldP
    push hdc
    call SelectObject@8
    push hPen
    call DeleteObject@4

    cmp  fxKind, 1
    jne  dps_fx_dec
    push 0022D6FFh
    call CreateSolidBrush@4
    mov  hBrush, eax
    push hBrush
    push hdc
    call SelectObject@8
    mov  hOldB, eax

    mov  eax, tx
    sub  eax, 18
    mov  ebx, ty
    sub  ebx, 18
    mov  ecx, tx
    add  ecx, 18
    mov  edx, ty
    add  edx, 18
    push edx
    push ecx
    push ebx
    push eax
    push hdc
    call Ellipse@20

    push hOldB
    push hdc
    call SelectObject@8
    push hBrush
    call DeleteObject@4
dps_fx_dec:
    dec  fxTimer

    ; ---- Right-Side Tactical Legend Panel --------------------------
dps_legend:
    INVOKE FillBox, hdc, 710, RAD_Y - 2, 928, RAD_Y + RAD_H + 2, 00241810h
    INVOKE DrawTextStr, hdc, 724, 120, OFFSET sLegTitle, 0033CCFFh, hFontMed

    INVOKE FillBox, hdc, 724, 156, 738, 170, 004433FFh
    INVOKE DrawTextStr, hdc, 748, 154, OFFSET sLeg1, 00E0E8F0h, hFontSm

    INVOKE FillBox, hdc, 724, 188, 738, 202, 0022D6FFh
    INVOKE DrawTextStr, hdc, 748, 186, OFFSET sLeg2, 00E0E8F0h, hFontSm

    INVOKE FillBox, hdc, 724, 220, 738, 234, 00F900D5h
    INVOKE DrawTextStr, hdc, 748, 218, OFFSET sLeg3, 00E0E8F0h, hFontSm

    INVOKE FillBox, hdc, 724, 252, 738, 266, 00E5C820h
    INVOKE DrawTextStr, hdc, 748, 250, OFFSET sLeg4, 00E0E8F0h, hFontSm

    INVOKE FillBox, hdc, 724, 284, 738, 298, 0066EE22h
    INVOKE DrawTextStr, hdc, 748, 282, OFFSET sLeg5, 00E0E8F0h, hFontSm

    INVOKE FillBox, hdc, 724, 316, 738, 330, 0033CCFFh
    INVOKE DrawTextStr, hdc, 748, 314, OFFSET sLeg6, 00E0E8F0h, hFontSm

    INVOKE FillBox, hdc, 724, 348, 738, 362, 00222288h
    INVOKE DrawTextStr, hdc, 748, 346, OFFSET sLeg7, 00E0E8F0h, hFontSm

    INVOKE DrawTextStr, hdc, 724, 410, OFFSET sLegTipA, 0088FF44h, hFontSm
    INVOKE DrawTextStr, hdc, 724, 430, OFFSET sLegTipB, 0088FF44h, hFontSm

    ; ---- Bottom Status & Controls Footer ---------------------------
    INVOKE FillBox, hdc, 16, 548, 928, 602, 00241810h
    INVOKE EntFindLock, curY, curX
    cmp  eax, -1
    je   dps_nolock_txt
    mov  esi, OFFSET ents
    lea  ebx, [esi + eax*ENT_SIZE]
    movzx edx, (ENTITY PTR [ebx]).e_hp
    push edx
    movzx eax, (ENTITY PTR [ebx]).e_kind
    lea  edx, typeNames[eax*8]
    push edx
    push curY
    push curX
    push OFFSET fmtCursor
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 24
    INVOKE DrawTextStr, hdc, 28, 554, OFFSET fmtBuf, 004455FFh, hFontSm
    jmp  dps_stat_line
dps_nolock_txt:
    push curY
    push curX
    push OFFSET fmtCursorNone
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 16
    INVOKE DrawTextStr, hdc, 28, 554, OFFSET fmtBuf, 00A0B0C0h, hFontSm

dps_stat_line:
    INVOKE DrawTextStr, hdc, 460, 554, statusPtr, 0033CCFFh, hFontSm
    INVOKE DrawTextStr, hdc, 28, 578, OFFSET sCtrlBar, 00788898h, hFontSm
    ret
DrawPlayScreen ENDP

DrawMenuScreen PROC USES eax, hdc:DWORD
    INVOKE FillBox, hdc, 120, 32, 824, 118, 002A1C12h
    INVOKE DrawTextStr, hdc, 195, 46, OFFSET sBanner, 0033CCFFh, hFontBig
    INVOKE DrawTextStr, hdc, 265, 84, OFFSET sSubBanner, 0090A4B8h, hFontSm

    ; Menu buttons (x=220..724, height=40, y starts at 145, step=48)
    INVOKE FillBox, hdc, 220, 145, 724, 185, 002E2414h
    INVOKE DrawTextStr, hdc, 245, 155, OFFSET sBtn1, 0066EE22h, hFontMed

    INVOKE FillBox, hdc, 220, 193, 724, 233, 002E2414h
    INVOKE DrawTextStr, hdc, 245, 203, OFFSET sBtn2, 00E8F0F8h, hFontMed

    INVOKE FillBox, hdc, 220, 241, 724, 281, 002E2414h
    INVOKE DrawTextStr, hdc, 245, 251, OFFSET sBtn3, 00E8F0F8h, hFontMed

    INVOKE FillBox, hdc, 220, 289, 724, 329, 002E2414h
    INVOKE DrawTextStr, hdc, 245, 299, OFFSET sBtn4, 00E8F0F8h, hFontMed

    INVOKE FillBox, hdc, 220, 337, 724, 377, 002E2414h
    INVOKE DrawTextStr, hdc, 245, 347, OFFSET sBtn5, 00E8F0F8h, hFontMed

    INVOKE FillBox, hdc, 220, 385, 724, 425, 002E2414h
    INVOKE DrawTextStr, hdc, 245, 395, OFFSET sBtn6, 00E8F0F8h, hFontMed

    INVOKE FillBox, hdc, 220, 433, 724, 473, 00221828h
    INVOKE DrawTextStr, hdc, 245, 443, OFFSET sBtn0, 005555FFh, hFontMed

    ; Pilot & Seed status bar
    INVOKE FillBox, hdc, 160, 502, 784, 544, 00241810h
    push gameSeed
    push OFFSET pilotRank
    push OFFSET pilotName
    push OFFSET fmtMenuPilot
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 20
    INVOKE DrawTextStr, hdc, 205, 513, OFFSET fmtBuf, 00FFE500h, hFontMed
    INVOKE DrawTextStr, hdc, 235, 565, OFFSET sMenuHint, 00788898h, hFontSm
    ret
DrawMenuScreen ENDP

DrawInputScreen PROC USES eax, hdc:DWORD
    INVOKE FillBox, hdc, 120, 130, 824, 430, 00241810h
    cmp  inputMode, INP_PROFILE
    je   dis_prof
    cmp  inputMode, INP_SEARCH
    je   dis_srch
    INVOKE DrawTextStr, hdc, 160, 160, OFFSET sInpSeedTitle, 0033CCFFh, hFontBig
    INVOKE DrawTextStr, hdc, 160, 210, OFFSET sInpSeedDesc, 00D0D8E0h, hFontSm
    jmp  dis_box
dis_prof:
    INVOKE DrawTextStr, hdc, 160, 160, OFFSET sInpProfTitle, 0033CCFFh, hFontBig
    INVOKE DrawTextStr, hdc, 160, 210, OFFSET sInpProfDesc, 00D0D8E0h, hFontSm
    jmp  dis_box
dis_srch:
    INVOKE DrawTextStr, hdc, 160, 160, OFFSET sInpSrchTitle, 0033CCFFh, hFontBig
    INVOKE DrawTextStr, hdc, 160, 210, OFFSET sInpSrchDesc, 00D0D8E0h, hFontSm
dis_box:
    INVOKE FillBox, hdc, 160, 255, 784, 305, 00141008h
    INVOKE DrawTextStr, hdc, 180, 268, OFFSET inputBuf, 0066EE22h, hFontBig
    INVOKE DrawTextStr, hdc, 160, 355, OFFSET sInpFooter, 008898A8h, hFontSm
    ret
DrawInputScreen ENDP

DrawScoreScreen PROC USES eax ebx ecx edx esi, hdc:DWORD
    LOCAL yPos:DWORD
    INVOKE FillBox, hdc, 110, 70, 834, 520, 00241810h
    INVOKE DrawTextStr, hdc, 245, 95, OFFSET sScrTitle, 0033CCFFh, hFontBig

    cmp  scoreCount, 0
    jne  dss_list
    INVOKE DrawTextStr, hdc, 210, 220, OFFSET sScrEmpty, 00A0B0C0h, hFontMed
    jmp  dss_search_res
dss_list:
    mov  yPos, 165
    xor  ebx, ebx
dss_loop:
    imul eax, ebx, SIZEOF HISCORE
    lea  esi, scores[eax]
    mov  edx, (HISCORE PTR [esi]).hs_wave
    push edx
    mov  edx, (HISCORE PTR [esi]).hs_score
    push edx
    push esi
    mov  eax, ebx
    inc  eax
    push eax
    push OFFSET fmtScoreRow
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 24
    INVOKE DrawTextStr, hdc, 175, yPos, OFFSET fmtBuf, 00E8F0F8h, hFontMed
    add  yPos, 42
    inc  ebx
    cmp  ebx, scoreCount
    jb   dss_loop

dss_search_res:
    cmp  searchResultIdx, -2
    je   dss_footer
    cmp  searchResultIdx, -1
    je   dss_notfound
    mov  eax, searchResultIdx
    inc  eax
    push eax
    push OFFSET searchBuf
    push OFFSET fmtFound
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 16
    INVOKE DrawTextStr, hdc, 210, 415, OFFSET fmtBuf, 0066EE22h, hFontMed
    jmp  dss_footer
dss_notfound:
    push OFFSET searchBuf
    push OFFSET fmtNotFound
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 12
    INVOKE DrawTextStr, hdc, 210, 415, OFFSET fmtBuf, 005555FFh, hFontMed
dss_footer:
    INVOKE DrawTextStr, hdc, 240, 470, OFFSET sBackHint, 008898A8h, hFontSm
    ret
DrawScoreScreen ENDP

DrawHelpScreen PROC USES eax, hdc:DWORD
    INVOKE FillBox, hdc, 80, 60, 864, 530, 00241810h
    INVOKE DrawTextStr, hdc, 255, 85, OFFSET sHlpTitle, 0033CCFFh, hFontBig
    INVOKE DrawTextStr, hdc, 120, 150, OFFSET sHlp1, 00E8F0F8h, hFontSm
    INVOKE DrawTextStr, hdc, 120, 190, OFFSET sHlp2, 00E8F0F8h, hFontSm
    INVOKE DrawTextStr, hdc, 120, 230, OFFSET sHlp3, 00E8F0F8h, hFontSm
    INVOKE DrawTextStr, hdc, 120, 270, OFFSET sHlp4, 00E8F0F8h, hFontSm
    INVOKE DrawTextStr, hdc, 120, 310, OFFSET sHlp5, 00E8F0F8h, hFontSm
    INVOKE DrawTextStr, hdc, 120, 350, OFFSET sHlp6, 00E8F0F8h, hFontSm
    INVOKE DrawTextStr, hdc, 120, 390, OFFSET sHlp7, 00E8F0F8h, hFontSm
    INVOKE DrawTextStr, hdc, 240, 475, OFFSET sBackHint, 008898A8h, hFontSm
    ret
DrawHelpScreen ENDP

DrawSumScreen PROC USES eax ebx edx, hdc:DWORD
    INVOKE FillBox, hdc, 160, 100, 784, 500, 00241810h
    INVOKE DrawTextStr, hdc, 255, 125, OFFSET sSumTitle, 0066EE22h, hFontBig

    push waveShots
    push OFFSET fmtSum1
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 12
    INVOKE DrawTextStr, hdc, 220, 195, OFFSET fmtBuf, 00E8F0F8h, hFontMed

    push statAcc
    push waveHits
    push OFFSET fmtSum2
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 16
    INVOKE DrawTextStr, hdc, 220, 235, OFFSET fmtBuf, 00E8F0F8h, hFontMed

    fld  fuel
    fistp tmpInt
    mov  eax, statAvg10
    xor  edx, edx
    mov  ebx, 10
    div  ebx
    push edx
    push eax
    push tmpInt
    push OFFSET fmtSum3
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 20
    INVOKE DrawTextStr, hdc, 220, 275, OFFSET fmtBuf, 00E8F0F8h, hFontMed

    mov  eax, baseHP
    imul eax, eax, 300
    mov  ebx, cityCount
    imul ebx, ebx, 200
    add  eax, ebx
    push eax
    push OFFSET fmtSum4
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 12
    INVOKE DrawTextStr, hdc, 220, 315, OFFSET fmtBuf, 0066EE22h, hFontMed

    push score
    push OFFSET fmtSum5
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 12
    INVOKE DrawTextStr, hdc, 220, 360, OFFSET fmtBuf, 0033CCFFh, hFontMed

    INVOKE DrawTextStr, hdc, 240, 440, OFFSET sBackHint, 008898A8h, hFontSm
    ret
DrawSumScreen ENDP

DrawEndScreen PROC USES eax, hdc:DWORD
    INVOKE FillBox, hdc, 140, 140, 804, 450, 00241810h
    cmp  endWon, 1
    je   des_win
    cmp  endWon, 2
    je   des_abort
    INVOKE DrawTextStr, hdc, 215, 180, OFFSET sLoseTitle, 005555FFh, hFontBig
    jmp  des_score
des_win:
    INVOKE DrawTextStr, hdc, 215, 180, OFFSET sWinTitle, 0066EE22h, hFontBig
    jmp  des_score
des_abort:
    INVOKE DrawTextStr, hdc, 245, 180, OFFSET sAbortTitle, 0033CCFFh, hFontBig
des_score:
    push score
    push OFFSET fmtFinal
    push OFFSET fmtBuf
    call wsprintfA
    add  esp, 12
    INVOKE DrawTextStr, hdc, 330, 265, OFFSET fmtBuf, 00FFE500h, hFontBig
    INVOKE DrawTextStr, hdc, 240, 375, OFFSET sBackHint, 008898A8h, hFontSm
    ret
DrawEndScreen ENDP

;=====================================================================
; Double-Buffered Master Render
;=====================================================================
RenderAll PROC USES eax ebx, hdcScreen:DWORD
    LOCAL memDC:DWORD, hBmp:DWORD, hOldBmp:DWORD
    push hdcScreen
    call CreateCompatibleDC@4
    mov  memDC, eax

    push CLIENT_H
    push CLIENT_W
    push hdcScreen
    call CreateCompatibleBitmap@12
    mov  hBmp, eax

    push hBmp
    push memDC
    call SelectObject@8
    mov  hOldBmp, eax

    push TRANSPARENT
    push memDC
    call SetBkMode@8

    ; Clear entire window background
    INVOKE FillBox, memDC, 0, 0, CLIENT_W, CLIENT_H, 001B100Bh

    mov  eax, uiState
    cmp  eax, ST_PLAY
    je   ra_play
    cmp  eax, ST_INPUT
    je   ra_input
    cmp  eax, ST_SCORES
    je   ra_scores
    cmp  eax, ST_HELP
    je   ra_help
    cmp  eax, ST_SUMMARY
    je   ra_sum
    cmp  eax, ST_END
    je   ra_end
    INVOKE DrawMenuScreen, memDC
    jmp  ra_blit
ra_play:
    INVOKE DrawPlayScreen, memDC
    jmp  ra_blit
ra_input:
    INVOKE DrawInputScreen, memDC
    jmp  ra_blit
ra_scores:
    INVOKE DrawScoreScreen, memDC
    jmp  ra_blit
ra_help:
    INVOKE DrawHelpScreen, memDC
    jmp  ra_blit
ra_sum:
    INVOKE DrawSumScreen, memDC
    jmp  ra_blit
ra_end:
    INVOKE DrawEndScreen, memDC

ra_blit:
    push SRCCOPY
    push 0
    push 0
    push memDC
    push CLIENT_H
    push CLIENT_W
    push 0
    push 0
    push hdcScreen
    call BitBlt@36

    push hOldBmp
    push memDC
    call SelectObject@8
    push hBmp
    call DeleteObject@4
    push memDC
    call DeleteDC@4
    ret
RenderAll ENDP

;=====================================================================
; Input & Menu Click Handlers
;=====================================================================
BeginInputMode PROC USES eax ecx edi, mode:DWORD
    mov  eax, mode
    mov  inputMode, eax
    mov  inputLen, 0
    cld
    xor  eax, eax
    mov  edi, OFFSET inputBuf
    mov  ecx, 40
    rep  stosb
    mov  uiState, ST_INPUT
    ret
BeginInputMode ENDP

SubmitInputGui PROC USES eax ebx ecx esi edi
    mov  eax, inputMode
    cmp  eax, INP_PROFILE
    je   sig_prof
    cmp  eax, INP_SEARCH
    je   sig_srch
    ; Parse numeric seed
    xor  eax, eax
    xor  ecx, ecx
    mov  esi, OFFSET inputBuf
sig_numloop:
    movzx edx, BYTE PTR [esi + ecx]
    test dl, dl
    jz   sig_numdone
    cmp  dl, '0'
    jb   sig_numbad
    cmp  dl, '9'
    ja   sig_numbad
    sub  dl, '0'
    imul eax, 10
    add  eax, edx
    inc  ecx
    jmp  sig_numloop
sig_numdone:
    test eax, eax
    jnz  sig_setseed
    INVOKE GetTickCount
sig_setseed:
    mov  gameSeed, eax
sig_numbad:
    mov  uiState, ST_MENU
    ret

sig_prof:
    cld
    xor  eax, eax
    mov  edi, OFFSET pilotBuf
    mov  ecx, 40
    rep  stosb
    mov  esi, OFFSET inputBuf
    mov  edi, OFFSET pilotBuf
    mov  ecx, 30
    rep  movsb
    call ParsePilot
    test eax, eax
    jnz  sig_prof_ok
    call ResetPilotGui
sig_prof_ok:
    mov  uiState, ST_MENU
    ret

sig_srch:
    cld
    xor  eax, eax
    mov  edi, OFFSET searchBuf
    mov  ecx, 16
    rep  stosb
    mov  esi, OFFSET inputBuf
    mov  edi, OFFSET searchBuf
    mov  ecx, NAME_LEN - 1
    rep  movsb
    INVOKE UpperStr, ADDR searchBuf
    INVOKE SearchPilot, ADDR searchBuf
    mov  searchResultIdx, eax
    mov  uiState, ST_SCORES
    ret
SubmitInputGui ENDP

HandleMenuClick PROC USES eax, mx:DWORD, my:DWORD
    cmp  mx, 220
    jb   hmc_done
    cmp  mx, 724
    ja   hmc_done
    mov  eax, my
    cmp  eax, 145
    jb   hmc_done
    cmp  eax, 185
    jbe  hmc_1
    cmp  eax, 193
    jb   hmc_done
    cmp  eax, 233
    jbe  hmc_2
    cmp  eax, 241
    jb   hmc_done
    cmp  eax, 281
    jbe  hmc_3
    cmp  eax, 289
    jb   hmc_done
    cmp  eax, 329
    jbe  hmc_4
    cmp  eax, 337
    jb   hmc_done
    cmp  eax, 377
    jbe  hmc_5
    cmp  eax, 385
    jb   hmc_done
    cmp  eax, 425
    jbe  hmc_6
    cmp  eax, 433
    jb   hmc_done
    cmp  eax, 473
    jbe  hmc_0
    jmp  hmc_done
hmc_1:
    call StartMissionGui
    jmp  hmc_done
hmc_2:
    INVOKE BeginInputMode, INP_PROFILE
    jmp  hmc_done
hmc_3:
    mov  searchResultIdx, -2
    mov  uiState, ST_SCORES
    jmp  hmc_done
hmc_4:
    INVOKE BeginInputMode, INP_SEARCH
    jmp  hmc_done
hmc_5:
    INVOKE BeginInputMode, INP_SEED
    jmp  hmc_done
hmc_6:
    mov  uiState, ST_HELP
    jmp  hmc_done
hmc_0:
    push 0
    call PostQuitMessage@4
hmc_done:
    ret
HandleMenuClick ENDP

;=====================================================================
; Window Procedure (WndProc)
;=====================================================================
WndProc PROC STDCALL USES ebx esi edi, hWnd:DWORD, uMsg:DWORD, wParam:DWORD, lParam:DWORD
    LOCAL hdc:DWORD, mx:DWORD, my:DWORD

    mov  eax, uMsg
    cmp  eax, WM_PAINT
    je   wp_paint
    cmp  eax, WM_TIMER
    je   wp_timer
    cmp  eax, WM_MOUSEMOVE
    je   wp_mousemove
    cmp  eax, WM_LBUTTONDOWN
    je   wp_lbutton
    cmp  eax, WM_RBUTTONDOWN
    je   wp_rbutton
    cmp  eax, WM_KEYDOWN
    je   wp_keydown
    cmp  eax, WM_CHAR
    je   wp_char
    cmp  eax, WM_DESTROY
    je   wp_destroy

    push lParam
    push wParam
    push uMsg
    push hWnd
    call DefWindowProcA@16
    ret

wp_paint:
    push OFFSET psBuf
    push hWnd
    call BeginPaint@8
    mov  hdc, eax
    INVOKE RenderAll, hdc
    push OFFSET psBuf
    push hWnd
    call EndPaint@8
    xor  eax, eax
    ret

wp_timer:
    cmp  uiState, ST_PLAY
    jne  wp_repaint
    INVOKE GetTickCount
    mov  ecx, eax
    sub  ecx, lastTickGui
    cmp  ecx, TICK_MS
    jb   wp_repaint
    mov  lastTickGui, eax
    call StepSimGui
wp_repaint:
    push 0
    push 0
    push hWnd
    call InvalidateRect@12
    xor  eax, eax
    ret

wp_mousemove:
    cmp  uiState, ST_PLAY
    jne  wp_done
    movzx eax, WORD PTR lParam
    mov  mx, eax
    mov  eax, lParam
    shr  eax, 16
    movzx eax, ax
    mov  my, eax

    ; Convert pixel (mx, my) -> grid (curX, curY) if inside radar
    cmp  mx, RAD_X
    jb   wp_done
    cmp  mx, RAD_X + RAD_W
    jae  wp_done
    cmp  my, RAD_Y
    jb   wp_done
    cmp  my, RAD_Y + RAD_H
    jae  wp_done

    mov  eax, mx
    sub  eax, RAD_X
    xor  edx, edx
    mov  ecx, CELL_W
    div  ecx
    mov  curX, eax

    mov  eax, my
    sub  eax, RAD_Y
    xor  edx, edx
    mov  ecx, CELL_H
    div  ecx
    mov  curY, eax
    jmp  wp_repaint

wp_lbutton:
    movzx eax, WORD PTR lParam
    mov  mx, eax
    mov  eax, lParam
    shr  eax, 16
    movzx eax, ax
    mov  my, eax

    mov  eax, uiState
    cmp  eax, ST_MENU
    je   wp_lb_menu
    cmp  eax, ST_PLAY
    je   wp_lb_play
    cmp  eax, ST_SUMMARY
    je   wp_next_wave
    cmp  eax, ST_SCORES
    je   wp_to_menu
    cmp  eax, ST_HELP
    je   wp_to_menu
    cmp  eax, ST_END
    je   wp_to_menu
    jmp  wp_done

wp_lb_menu:
    INVOKE HandleMenuClick, mx, my
    jmp  wp_repaint

wp_lb_play:
    cmp  mx, RAD_X
    jb   wp_done
    cmp  mx, RAD_X + RAD_W
    jae  wp_done
    cmp  my, RAD_Y
    jb   wp_done
    cmp  my, RAD_Y + RAD_H
    jae  wp_done

    mov  eax, mx
    sub  eax, RAD_X
    xor  edx, edx
    mov  ecx, CELL_W
    div  ecx
    mov  curX, eax

    mov  eax, my
    sub  eax, RAD_Y
    xor  edx, edx
    mov  ecx, CELL_H
    div  ecx
    mov  curY, eax

    call FireInterceptor
    mov  eax, msgTblGui[eax*4]
    mov  statusPtr, eax
    jmp  wp_repaint

wp_rbutton:
    cmp  uiState, ST_PLAY
    jne  wp_done
    call EntNextTarget
    test eax, eax
    jz   wp_rb_none
    mov  statusPtr, OFFSET msgLockedGui
    jmp  wp_repaint
wp_rb_none:
    mov  statusPtr, OFFSET msgNoLockGui
    jmp  wp_repaint

wp_keydown:
    mov  edx, wParam
    mov  eax, uiState
    cmp  eax, ST_MENU
    je   wp_kd_menu
    cmp  eax, ST_PLAY
    je   wp_kd_play
    cmp  eax, ST_INPUT
    je   wp_kd_input
    cmp  eax, ST_SUMMARY
    je   wp_kd_sum
    ; ST_SCORES / ST_HELP / ST_END
    cmp  edx, 0Dh                       ; VK_RETURN
    je   wp_to_menu
    cmp  edx, 1Bh                       ; VK_ESCAPE
    je   wp_to_menu
    cmp  edx, 20h                       ; VK_SPACE
    je   wp_to_menu
    jmp  wp_done

wp_kd_sum:
    cmp  edx, 0Dh
    je   wp_next_wave
    cmp  edx, 20h
    je   wp_next_wave
    jmp  wp_done

wp_next_wave:
    inc  wave
    cmp  wave, MAX_WAVES
    jbe  wp_nw_go
    mov  wave, MAX_WAVES
    mov  endWon, 1
    INVOKE AddScore, score, wave
    call SaveScores
    mov  uiState, ST_END
    jmp  wp_repaint
wp_nw_go:
    call StartWaveGui
    INVOKE GetTickCount
    mov  lastTickGui, eax
    mov  uiState, ST_PLAY
    jmp  wp_repaint

wp_to_menu:
    mov  uiState, ST_MENU
    jmp  wp_repaint

wp_kd_menu:
    cmp  edx, '1'
    je   wp_m1
    cmp  edx, '2'
    je   wp_m2
    cmp  edx, '3'
    je   wp_m3
    cmp  edx, '4'
    je   wp_m4
    cmp  edx, '5'
    je   wp_m5
    cmp  edx, '6'
    je   wp_m6
    cmp  edx, '0'
    je   wp_m0
    jmp  wp_done
wp_m1:
    call StartMissionGui
    jmp  wp_repaint
wp_m2:
    INVOKE BeginInputMode, INP_PROFILE
    jmp  wp_repaint
wp_m3:
    mov  searchResultIdx, -2
    mov  uiState, ST_SCORES
    jmp  wp_repaint
wp_m4:
    INVOKE BeginInputMode, INP_SEARCH
    jmp  wp_repaint
wp_m5:
    INVOKE BeginInputMode, INP_SEED
    jmp  wp_repaint
wp_m6:
    mov  uiState, ST_HELP
    jmp  wp_repaint
wp_m0:
    push 0
    call PostQuitMessage@4
    jmp  wp_done

wp_kd_play:
    xor  ecx, ecx
    cmp  edx, KEY_ESC
    je   wp_p_abort
    cmp  edx, KEY_LEFT
    je   wp_p_left
    cmp  edx, KEY_A
    je   wp_p_left
    cmp  edx, KEY_RIGHT
    je   wp_p_right
    cmp  edx, KEY_D
    je   wp_p_right
    cmp  edx, KEY_UP
    je   wp_p_up
    cmp  edx, KEY_W
    je   wp_p_up
    cmp  edx, KEY_DOWN
    je   wp_p_down
    cmp  edx, KEY_S
    je   wp_p_down
    cmp  edx, KEY_TAB
    je   wp_rbutton
    cmp  edx, KEY_E
    je   wp_rbutton
    cmp  edx, KEY_SPACE
    je   wp_p_fire
    cmp  edx, KEY_F
    je   wp_p_fire
    jmp  wp_done
wp_p_left:
    mov  eax, curX
    dec  eax
    cmp  eax, ecx
    cmovl eax, ecx
    mov  curX, eax
    jmp  wp_repaint
wp_p_right:
    mov  eax, curX
    inc  eax
    mov  ecx, GRID_W - 1
    cmp  eax, ecx
    cmovg eax, ecx
    mov  curX, eax
    jmp  wp_repaint
wp_p_up:
    mov  eax, curY
    dec  eax
    cmp  eax, ecx
    cmovl eax, ecx
    mov  curY, eax
    jmp  wp_repaint
wp_p_down:
    mov  eax, curY
    inc  eax
    mov  ecx, GRID_H - 1
    cmp  eax, ecx
    cmovg eax, ecx
    mov  curY, eax
    jmp  wp_repaint
wp_p_fire:
    call FireInterceptor
    mov  eax, msgTblGui[eax*4]
    mov  statusPtr, eax
    jmp  wp_repaint
wp_p_abort:
    mov  endWon, 2
    INVOKE AddScore, score, wave
    call SaveScores
    mov  uiState, ST_END
    jmp  wp_repaint

wp_kd_input:
    cmp  edx, 1Bh                       ; ESC
    je   wp_to_menu
    cmp  edx, 0Dh                       ; ENTER
    jne  wp_done
    call SubmitInputGui
    jmp  wp_repaint

wp_char:
    cmp  uiState, ST_INPUT
    jne  wp_done
    mov  eax, wParam
    cmp  eax, 08h                       ; Backspace
    jne  wp_ch_add
    cmp  inputLen, 0
    je   wp_done
    dec  inputLen
    mov  ecx, inputLen
    mov  BYTE PTR inputBuf[ecx], 0
    jmp  wp_repaint
wp_ch_add:
    cmp  eax, 20h
    jb   wp_done
    cmp  eax, 7Eh
    ja   wp_done
    cmp  inputLen, 28
    jae  wp_done
    mov  ecx, inputLen
    mov  BYTE PTR inputBuf[ecx], al
    inc  inputLen
    mov  BYTE PTR inputBuf[ecx+1], 0
    jmp  wp_repaint

wp_destroy:
    push TIMER_ID
    push hWnd
    call KillTimer@8
    push 0
    call PostQuitMessage@4
wp_done:
    xor  eax, eax
    ret
WndProc ENDP

;=====================================================================
; Program Entry Point
;=====================================================================
main PROC
    LOCAL hInst:DWORD, hCur:DWORD

    INVOKE GetTickCount
    mov  gameSeed, eax
    INVOKE LcgSeed, eax
    call ResetPilotGui
    call LoadScores

    ; Create GDI Fonts
    push OFFSET szFontTitle
    push 0
    push 0
    push 0
    push 0
    push 0
    push 0
    push 0
    push 0
    push 700
    push 0
    push 0
    push 0
    push 24
    call CreateFontA@56
    mov  hFontBig, eax

    push OFFSET szFontMain
    push 0
    push 0
    push 0
    push 0
    push 0
    push 0
    push 0
    push 0
    push 700
    push 0
    push 0
    push 0
    push 17
    call CreateFontA@56
    mov  hFontMed, eax

    push OFFSET szFontMain
    push 0
    push 0
    push 0
    push 0
    push 0
    push 0
    push 0
    push 0
    push 400
    push 0
    push 0
    push 0
    push 14
    call CreateFontA@56
    mov  hFontSm, eax

    push 0
    call GetModuleHandleA@4
    mov  hInst, eax

    push IDC_CROSS
    push 0
    call LoadCursorA@8
    mov  hCur, eax

    mov  wc.style, 3                    ; CS_HREDRAW | CS_VREDRAW
    mov  wc.lpfnWndProc, OFFSET WndProc
    mov  wc.cbClsExtra, 0
    mov  wc.cbWndExtra, 0
    mov  eax, hInst
    mov  wc.hInstance, eax
    mov  wc.hIcon, 0
    mov  eax, hCur
    mov  wc.hCursor, eax
    mov  wc.hbrBackground, 0
    mov  wc.lpszMenuName, 0
    mov  wc.lpszClassName, OFFSET szClassName

    push OFFSET wc
    call RegisterClassA@4

    push 0
    push hInst
    push 0
    push 0
    push WIN_H
    push WIN_W
    push 60
    push 120
    push WIN_STYLE
    push OFFSET szWinTitle
    push OFFSET szClassName
    push 0
    call CreateWindowExA@48
    mov  hMainWnd, eax

    push SW_SHOWNORMAL
    push hMainWnd
    call ShowWindow@8

    push hMainWnd
    call UpdateWindow@4

    push 0
    push FRAME_MS
    push TIMER_ID
    push hMainWnd
    call SetTimer@16

msg_loop:
    push 0
    push 0
    push 0
    push OFFSET msg
    call GetMessageA@16
    test eax, eax
    jz   msg_exit
    push OFFSET msg
    call TranslateMessage@4
    push OFFSET msg
    call DispatchMessageA@4
    jmp  msg_loop

msg_exit:
    push hFontBig
    call DeleteObject@4
    push hFontMed
    call DeleteObject@4
    push hFontSm
    call DeleteObject@4
    INVOKE ExitProcess, 0
main ENDP

END main