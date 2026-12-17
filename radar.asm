; =====================================================================
;  radar.asm  -  FPU maths: radar sweep, bearings, ballistics, fuel,
;                accuracy, 3x3 proximity fire control & wave stats
; =====================================================================
INCLUDE defs.inc
PUBLIC RadarAdvance, RadarScan, NearTower, BearingDeg, CalcDist
PUBLIC FireInterceptor, WaveStats

.code
;---------------------------------------------------------------------
; RadarAdvance : sweepAngle += 25 degrees; wraps to 0 after 180
RadarAdvance PROC
    fld  sweepAngle
    fadd sweepStep
    fstp sweepAngle
    fld  sweepAngle
    fistp tmpInt
    cmp  tmpInt, 180
    jle  ra_done
    fldz
    fstp sweepAngle
ra_done:
    ret
RadarAdvance ENDP

;---------------------------------------------------------------------
; BearingDeg : EAX = bearing (0..180 degrees) of cell (px,py) seen from
;              the launcher, computed with FPATAN (atan2) in the FPU
BearingDeg PROC, px:DWORD, py:DWORD
    LOCAL dxv:SDWORD, dyv:SDWORD, res:DWORD
    mov  eax, px
    sub  eax, BASE_X
    mov  dxv, eax
    mov  eax, BASE_Y
    sub  eax, py
    mov  dyv, eax
    fild dyv
    fild dxv
    fpatan
    fmul rad2deg
    fistp res
    mov  eax, res
    ret
BearingDeg ENDP

;---------------------------------------------------------------------
; NearTower : EAX = 1 if cell (px,py) lies inside any tower's coverage
NearTower PROC USES ebx ecx edx, px:DWORD, py:DWORD
    xor  ecx, ecx
nt_loop:
    cmp  ecx, NUM_TOWERS
    jae  nt_no
    movzx eax, BYTE PTR towerCol[ecx]
    sub  eax, px
    mov  edx, eax
    neg  edx
    cmp  eax, 0
    cmovl eax, edx
    movzx ebx, BYTE PTR towerRow[ecx]
    sub  ebx, py
    mov  edx, ebx
    neg  edx
    cmp  ebx, 0
    cmovl ebx, edx
    cmp  eax, ebx
    cmovl eax, ebx
    cmp  eax, TOWER_RANGE
    jle  nt_yes
    inc  ecx
    jmp  nt_loop
nt_yes:
    mov  eax, 1
    ret
nt_no:
    xor  eax, eax
    ret
NearTower ENDP

;---------------------------------------------------------------------
; RadarScan : decides which enemies the player can see
RadarScan PROC USES eax ebx ecx edx esi edi
    LOCAL ox:DWORD, oy:DWORD
    ASSUME edi:PTR ENTITY
    fld  sweepAngle
    fistp sweepInt
    mov  esi, OFFSET ents
    xor  ecx, ecx
rs_loop:
    cmp  ecx, MAX_ENT
    jae  rs_done
    lea  edi, [esi + ecx*ENT_SIZE]
    movzx ebx, [edi].e_flags
    bt   ebx, FL_ACTIVE
    jnc  rs_next
    btr  ebx, FL_VISIBLE
    movzx eax, [edi].e_x
    mov  ox, eax
    movzx eax, [edi].e_y
    mov  oy, eax
    INVOKE NearTower, ox, oy
    test eax, eax
    jnz  rs_vis
    bt   ebx, FL_STEALTH
    jc   rs_store
    INVOKE BearingDeg, ox, oy
    mov  edx, sweepInt
    cmp  eax, edx
    jl   rs_store
    add  edx, SWEEP_WIDTH
    cmp  eax, edx
    jg   rs_store
rs_vis:
    bts  ebx, FL_VISIBLE
rs_store:
    mov  [edi].e_flags, bl
rs_next:
    inc  ecx
    jmp  rs_loop
rs_done:
    ASSUME edi:NOTHING
    ret
RadarScan ENDP

;---------------------------------------------------------------------
; CalcDist : distance launcher -> target.   in: EAX = dx, EDX = dy
;            out: distF = sqrt(dx*dx + dy*dy)   (ENTER / LEAVE frame)
CalcDist PROC
    enter 8, 0
    mov  [ebp-4], eax
    mov  [ebp-8], edx
    fild DWORD PTR [ebp-4]
    fmul st(0), st(0)
    fild DWORD PTR [ebp-8]
    fmul st(0), st(0)
    faddp st(1), st(0)
    fsqrt
    fstp distF
    leave
    ret
CalcDist ENDP

;---------------------------------------------------------------------
; FireInterceptor : 3x3 proximity lock-on + visual laser/explosion fx
;   returns EAX: 0 no contact, 1 destroyed, 2 damaged, 3 missed,
;                4 not enough fuel, 5 out of ammo
FireInterceptor PROC USES ebx ecx edx esi
    LOCAL idx:SDWORD
    cmp  ammo, 0
    jle  fi_noammo

    ; Check 3x3 lock-on first; if a target is nearby, snap reticle onto it!
    INVOKE EntFindLock, curY, curX
    mov  idx, eax
    cmp  eax, -1
    je   fi_nolock
    mov  esi, OFFSET ents
    lea  ebx, [esi + eax*ENT_SIZE]
    movzx edx, (ENTITY PTR [ebx]).e_x
    mov  curX, edx
    movzx edx, (ENTITY PTR [ebx]).e_y
    mov  curY, edx
fi_nolock:

    mov  eax, curX
    sub  eax, BASE_X
    mov  edx, BASE_Y
    sub  edx, curY
    call CalcDist

    fld  distF
    fmul fuelPerCell
    fadd fuelBase
    fstp costF

    fld  fuel
    fld  costF
    fcomip st(0), st(1)
    fstp st(0)
    ja   fi_nofuel

    fld  fuel
    fsub costF
    fstp fuel
    fld  fuelUsed
    fadd costF
    fstp fuelUsed
    dec  ammo
    inc  waveShots

    ; Trigger visual laser + explosion animation at (curX, curY)
    mov  eax, curX
    mov  fxCol, eax
    mov  eax, curY
    mov  fxRow, eax
    mov  fxTimer, 5
    mov  fxKind, 2

    fld  distF
    fmul accPerCell
    fsubr c100
    fistp accInt
    mov  eax, accInt
    mov  ecx, MIN_ACC
    cmp  eax, ecx
    cmovl eax, ecx
    mov  accInt, eax
    mov  lastAcc, eax

    cmp  idx, -1
    je   fi_nocontact
    INVOKE LcgRange, 100
    cmp  eax, accInt
    jae  fi_miss
    inc  waveHits
    mov  fxKind, 1                      ; bright explosion flash
    INVOKE EntDamage, idx
    test eax, eax
    jnz  fi_kill
    mov  eax, 2
    ret
fi_kill:
    mov  eax, 1
    ret
fi_miss:
    mov  eax, 3
    ret
fi_nocontact:
    xor  eax, eax
    ret
fi_nofuel:
    mov  eax, 4
    ret
fi_noammo:
    mov  eax, 5
    ret
FireInterceptor ENDP

;---------------------------------------------------------------------
; WaveStats : end-of-wave numbers computed with the FPU
WaveStats PROC
    mov  statAcc, 0
    mov  statAvg10, 0
    cmp  waveShots, 0
    je   ws_done
    fild waveHits
    fmul c100
    fidiv waveShots
    fistp statAcc
    fld  fuelUsed
    fidiv waveShots
    fmul c10
    fistp statAvg10
ws_done:
    ret
WaveStats ENDP

END