; =====================================================================
;  entity.asm  -  ENTITY array: spawning, movement, damage, bit flags,
;                 3x3 proximity lock-on, and TAB target cycling
; =====================================================================
INCLUDE defs.inc
PUBLIC EntClearAll, EntSpawn, EntUpdateAll, StepEntity, EntFindAt
PUBLIC EntFindLock, EntNextTarget, EntDamage, EntCount, EntBuildOverlay

.data
lockDX      SBYTE 0, -1, 1, 0, 0, -1, 1, -1, 1
lockDY      SBYTE 0,  0, 0,-1, 1, -1,-1,  1, 1

.code
;---------------------------------------------------------------------
EntClearAll PROC USES eax ecx edi
    cld
    xor  eax, eax
    mov  edi, OFFSET ents
    mov  ecx, MAX_ENT * ENT_SIZE
    rep  stosb
    mov  edi, OFFSET ovl
    mov  ecx, GRID_SIZE
    rep  stosb
    ret
EntClearAll ENDP

;---------------------------------------------------------------------
; EntSpawn : create one enemy in a free slot.  EAX = 1 ok / 0 array full
EntSpawn PROC USES ebx ecx edx esi edi
    LOCAL kindV:DWORD, colV:DWORD
    ASSUME edi:PTR ENTITY
    mov  esi, OFFSET ents
    xor  ecx, ecx
sp_find:
    cmp  ecx, MAX_ENT
    jae  sp_fail
    lea  edi, [esi + ecx*ENT_SIZE]
    movzx eax, [edi].e_flags
    bt   eax, FL_ACTIVE
    jnc  sp_found
    inc  ecx
    jmp  sp_find
sp_found:
    INVOKE LcgRange, 100
    mov  edx, ET_WARHEAD                ; 0..54  warhead
    mov  ebx, ET_JET                    ; 55..84 jet
    cmp  eax, 55
    cmovae edx, ebx
    cmp  eax, 85
    jb   sp_kind_done
    cmp  wave, 2
    jb   sp_kind_done
    mov  edx, ET_DRONE                  ; 85..99 stealth drone (wave >= 2)
sp_kind_done:
    mov  kindV, edx
    INVOKE LcgRange, GRID_W
    mov  colV, eax

    mov  [edi].e_x, al
    mov  [edi].e_y, 0
    mov  [edi].e_tx, 0
    mov  [edi].e_ty, 0
    mov  [edi].e_flags, M_ACTIVE
    mov  eax, kindV
    mov  [edi].e_kind, al
    cmp  eax, ET_JET
    je   sp_jet
    cmp  eax, ET_DRONE
    je   sp_drone
    ; ---- warhead: 1 HP, steady descent
    mov  [edi].e_hp, 1
    mov  [edi].e_speed, 1
    jmp  sp_ok
sp_jet:                                 ; ---- jet: 2 HP, zig-zags sideways
    mov  [edi].e_hp, 2
    mov  [edi].e_speed, 1
    INVOKE LcgRange, 2
    mov  [edi].e_tx, al
    jmp  sp_ok
sp_drone:                               ; ---- drone: stealth, BFS routed
    mov  [edi].e_hp, 1
    mov  [edi].e_speed, 1
    movzx eax, [edi].e_flags
    bts  eax, FL_STEALTH
    mov  [edi].e_flags, al
    INVOKE PickCity
    mov  [edi].e_tx, al
    mov  [edi].e_ty, BASE_Y
sp_ok:
    ASSUME edi:NOTHING
    mov  eax, 1
    ret
sp_fail:
    ASSUME edi:NOTHING
    xor  eax, eax
    ret
EntSpawn ENDP

;---------------------------------------------------------------------
; StepEntity : move one entity; ground impact -> recursive blast
StepEntity PROC USES ebx ecx edx esi edi, i:DWORD
    LOCAL newRow:DWORD, newCol:DWORD
    ASSUME edi:PTR ENTITY
    mov  esi, OFFSET ents
    mov  eax, i
    lea  edi, [esi + eax*ENT_SIZE]
    test [edi].e_flags, M_ACTIVE
    jz   se_done
    movzx eax, [edi].e_kind
    cmp  eax, ET_WARHEAD
    je   se_warhead
    cmp  eax, ET_JET
    je   se_jet
    cmp  eax, ET_DRONE
    je   se_drone
    jmp  se_done

se_warhead:
    movzx eax, [edi].e_y
    movzx ebx, [edi].e_speed
    add  eax, ebx
    mov  newRow, eax
    movzx eax, [edi].e_x
    mov  newCol, eax
    jmp  se_apply

se_jet:
    movzx eax, [edi].e_y
    inc  eax
    mov  newRow, eax
    movzx eax, [edi].e_x
    movzx ebx, [edi].e_tx
    test ebx, ebx
    jz   se_jleft
    cmp  eax, GRID_W - 1
    jb   se_jr_ok
    mov  [edi].e_tx, 0
    dec  eax
    jmp  se_jstore
se_jr_ok:
    inc  eax
    jmp  se_jstore
se_jleft:
    test eax, eax
    jnz  se_jl_ok
    mov  [edi].e_tx, 1
    inc  eax
    jmp  se_jstore
se_jl_ok:
    dec  eax
se_jstore:
    mov  newCol, eax
    jmp  se_apply

se_drone:
    movzx eax, [edi].e_ty
    movzx ebx, [edi].e_tx
    INVOKE BfsDistField, eax, ebx
    movzx eax, [edi].e_y
    mov  newRow, eax
    movzx eax, [edi].e_x
    mov  newCol, eax
    movzx ecx, [edi].e_speed
    jecxz se_dcheck
se_dstep:
    INVOKE BestStep, newRow, newCol
    xor  edx, edx
    mov  ebx, GRID_W
    div  ebx
    mov  newRow, eax
    mov  newCol, edx
    loop se_dstep
se_dcheck:
    movzx eax, [edi].e_ty
    cmp  eax, newRow
    jne  se_store
    movzx eax, [edi].e_tx
    cmp  eax, newCol
    jne  se_store
    jmp  se_impact

se_apply:
    mov  eax, newRow
    cmp  eax, BASE_Y
    jb   se_store
se_impact:
    INVOKE Detonate, BASE_Y, newCol
    movzx eax, [edi].e_flags
    btr  eax, FL_ACTIVE
    mov  [edi].e_flags, al
    inc  impacts
    jmp  se_done
se_store:
    mov  eax, newRow
    mov  [edi].e_y, al
    mov  eax, newCol
    mov  [edi].e_x, al
se_done:
    ASSUME edi:NOTHING
    ret
StepEntity ENDP

;---------------------------------------------------------------------
EntUpdateAll PROC USES ecx
    mov  impacts, 0
    xor  ecx, ecx
ua_loop:
    INVOKE StepEntity, ecx
    inc  ecx
    cmp  ecx, MAX_ENT
    jb   ua_loop
    ret
EntUpdateAll ENDP

;---------------------------------------------------------------------
; EntFindAt : EAX = index of VISIBLE active entity at exact (row,col) or -1
EntFindAt PROC USES ebx ecx edx esi edi, row:DWORD, col:DWORD
    ASSUME edi:PTR ENTITY
    mov  esi, OFFSET ents
    xor  ecx, ecx
ef_loop:
    cmp  ecx, MAX_ENT
    jae  ef_none
    lea  edi, [esi + ecx*ENT_SIZE]
    movzx eax, [edi].e_flags
    and  eax, M_ACTIVE OR M_VISIBLE
    cmp  eax, M_ACTIVE OR M_VISIBLE
    jne  ef_next
    movzx eax, [edi].e_y
    cmp  eax, row
    jne  ef_next
    movzx eax, [edi].e_x
    cmp  eax, col
    jne  ef_next
    mov  eax, ecx
    ASSUME edi:NOTHING
    ret
ef_next:
    inc  ecx
    jmp  ef_loop
ef_none:
    ASSUME edi:NOTHING
    mov  eax, -1
    ret
EntFindAt ENDP

;---------------------------------------------------------------------
; EntFindLock : checks (row,col) AND all 8 adjacent cells (3x3 lock-on)
;               so near-misses still lock onto moving targets!
EntFindLock PROC USES ebx ecx edx, row:DWORD, col:DWORD
    LOCAL rTest:SDWORD, cTest:SDWORD
    xor  ecx, ecx
efl_loop:
    cmp  ecx, 9
    jae  efl_none
    movsx eax, BYTE PTR lockDY[ecx]
    add  eax, row
    mov  rTest, eax
    movsx edx, BYTE PTR lockDX[ecx]
    add  edx, col
    mov  cTest, edx

    cmp  rTest, 0
    jl   efl_next
    cmp  rTest, GRID_H
    jge  efl_next
    cmp  cTest, 0
    jl   efl_next
    cmp  cTest, GRID_W
    jge  efl_next

    INVOKE EntFindAt, rTest, cTest
    cmp  eax, -1
    jne  efl_found
efl_next:
    inc  ecx
    jmp  efl_loop
efl_found:
    ret
efl_none:
    mov  eax, -1
    ret
EntFindLock ENDP

;---------------------------------------------------------------------
; EntNextTarget : cycles curX/curY to the next active+visible contact
;                 EAX = 1 if locked onto a target, 0 if none visible
EntNextTarget PROC USES ebx ecx esi edi
    ASSUME edi:PTR ENTITY
    mov  esi, OFFSET ents
    xor  ecx, ecx
ent_loop:
    cmp  ecx, MAX_ENT
    jae  ent_none
    mov  eax, lockIdx
    inc  eax
    cmp  eax, MAX_ENT
    jb   ent_okidx
    xor  eax, eax
ent_okidx:
    mov  lockIdx, eax
    lea  edi, [esi + eax*ENT_SIZE]
    movzx ebx, [edi].e_flags
    and  ebx, M_ACTIVE OR M_VISIBLE
    cmp  ebx, M_ACTIVE OR M_VISIBLE
    je   ent_lock
    inc  ecx
    jmp  ent_loop
ent_lock:
    movzx eax, [edi].e_x
    mov  curX, eax
    movzx eax, [edi].e_y
    mov  curY, eax
    ASSUME edi:NOTHING
    mov  eax, 1
    ret
ent_none:
    ASSUME edi:NOTHING
    xor  eax, eax
    ret
EntNextTarget ENDP

;---------------------------------------------------------------------
; EntDamage : remove 1 HP; on death clear ACTIVE and add points.
;             EAX = 1 destroyed, 0 only damaged
EntDamage PROC USES esi edi, idx:DWORD
    ASSUME edi:PTR ENTITY
    mov  esi, OFFSET ents
    mov  eax, idx
    lea  edi, [esi + eax*ENT_SIZE]
    dec  [edi].e_hp
    jnz  ed_alive
    movzx eax, [edi].e_flags
    btr  eax, FL_ACTIVE
    mov  [edi].e_flags, al
    movzx eax, [edi].e_kind
    mov  eax, killPts[eax*4]
    add  score, eax
    ASSUME edi:NOTHING
    mov  eax, 1
    ret
ed_alive:
    ASSUME edi:NOTHING
    xor  eax, eax
    ret
EntDamage ENDP

;---------------------------------------------------------------------
; EntCount : EAX = number of active entities (BT + ADC trick)
EntCount PROC USES ebx ecx esi
    mov  esi, OFFSET ents
    xor  ebx, ebx
    xor  ecx, ecx
ec_loop:
    movzx eax, (ENTITY PTR [esi + ecx*ENT_SIZE]).e_flags
    bt   eax, FL_ACTIVE
    adc  ebx, 0
    inc  ecx
    cmp  ecx, MAX_ENT
    jb   ec_loop
    mov  eax, ebx
    ret
EntCount ENDP

;---------------------------------------------------------------------
; EntBuildOverlay : ovl[cell] = kind for every ACTIVE and VISIBLE entity
EntBuildOverlay PROC USES eax ebx ecx edx esi edi
    cld
    xor  eax, eax
    mov  edi, OFFSET ovl
    mov  ecx, GRID_SIZE
    rep  stosb
    mov  esi, OFFSET ents
    xor  ecx, ecx
eb_loop:
    lea  edx, [esi + ecx*ENT_SIZE]
    movzx eax, (ENTITY PTR [edx]).e_flags
    and  eax, M_ACTIVE OR M_VISIBLE
    cmp  eax, M_ACTIVE OR M_VISIBLE
    jne  eb_next
    movzx eax, (ENTITY PTR [edx]).e_y
    imul eax, eax, GRID_W
    movzx ebx, (ENTITY PTR [edx]).e_x
    add  eax, ebx
    movzx ebx, (ENTITY PTR [edx]).e_kind
    mov  BYTE PTR ovl[eax], bl
eb_next:
    inc  ecx
    cmp  ecx, MAX_ENT
    jb   eb_loop
    ret
EntBuildOverlay ENDP

END