; =====================================================================
;  grid.asm  -  2D airspace map, recursive flood-fill blast, BFS pathing
; =====================================================================
INCLUDE defs.inc
PUBLIC GridClear, GridGenerate, Detonate, FloodBlast, BfsDistField, BestStep, PickCity

.code
;---------------------------------------------------------------------
; GridClear : zero the map and the marks, set distance field to 255
GridClear PROC USES eax ecx edi
    cld
    xor  eax, eax
    mov  edi, OFFSET grid
    mov  ecx, GRID_SIZE
    rep  stosb
    mov  edi, OFFSET markMap
    mov  ecx, GRID_SIZE
    rep  stosb
    mov  edi, OFFSET distMap
    mov  ecx, GRID_SIZE
    mov  al, 255
    rep  stosb
    ret
GridClear ENDP

;---------------------------------------------------------------------
; GridGenerate : cities + launcher on the ground row, radar towers
;                scattered with the (seeded) LCG, one per 6-column strip
GridGenerate PROC USES eax ebx ecx edx esi
    call GridClear
    mov  esi, OFFSET grid
    xor  ecx, ecx
gg_city:
    movzx eax, BYTE PTR cityCols[ecx]
    mov  BYTE PTR [esi + eax + BASE_Y*GRID_W], CELL_CITY
    inc  ecx
    cmp  ecx, NUM_CITIES
    jb   gg_city
    mov  BYTE PTR [esi + BASE_X + BASE_Y*GRID_W], CELL_BASE
    mov  cityCount, NUM_CITIES

    xor  ecx, ecx
gg_tower:
    INVOKE LcgRange, 5
    imul ebx, ecx, 6
    add  ebx, eax                       ; column = strip*6 + rand(5)
    mov  BYTE PTR towerCol[ecx], bl
    INVOKE LcgRange, 5
    add  eax, 3                         ; row 3..7
    mov  BYTE PTR towerRow[ecx], al
    imul eax, eax, GRID_W
    add  eax, ebx
    mov  BYTE PTR [esi + eax], CELL_TOWER
    inc  ecx
    cmp  ecx, NUM_TOWERS
    jb   gg_tower
    ret
GridGenerate ENDP

;---------------------------------------------------------------------
; Detonate : clear the visit marks, then start the recursive blast
Detonate PROC USES eax ecx edi, row:DWORD, col:DWORD
    cld
    xor  eax, eax
    mov  edi, OFFSET markMap
    mov  ecx, GRID_SIZE
    rep  stosb
    INVOKE FloodBlast, row, col, BLAST_RAD
    ret
Detonate ENDP

;---------------------------------------------------------------------
; FloodBlast : RECURSIVE flood fill.  The blast spreads to the four
; neighbours while radius > 0.  Radar towers are hardened and absorb it.
FloodBlast PROC USES eax ebx esi, row:SDWORD, col:SDWORD, rad:SDWORD
    cmp  row, 0
    jl   fb_done
    cmp  row, GRID_H
    jge  fb_done
    cmp  col, 0
    jl   fb_done
    cmp  col, GRID_W
    jge  fb_done

    imul esi, row, GRID_W
    add  esi, col                       ; esi = row*W + col
    mov  ebx, OFFSET markMap
    cmp  BYTE PTR [ebx + esi], 0        ; base + index addressing
    jne  fb_done                        ; already visited
    mov  BYTE PTR [ebx + esi], 1

    mov  ebx, OFFSET grid
    movzx eax, BYTE PTR [ebx + esi]
    cmp  eax, CELL_TOWER
    je   fb_done                        ; hardened target
    cmp  eax, CELL_CITY
    jne  fb_notcity
    dec  cityCount
    mov  BYTE PTR [ebx + esi], CELL_CRATER
    jmp  fb_spread
fb_notcity:
    cmp  eax, CELL_BASE
    jne  fb_notbase
    dec  baseHP
    jmp  fb_spread
fb_notbase:
    cmp  eax, CELL_EMPTY
    jne  fb_spread
    mov  BYTE PTR [ebx + esi], CELL_CRATER
fb_spread:
    cmp  rad, 0
    jle  fb_done
    mov  eax, rad
    dec  eax
    mov  ebx, row
    dec  ebx
    INVOKE FloodBlast, ebx, col, eax    ; north
    mov  ebx, row
    inc  ebx
    INVOKE FloodBlast, ebx, col, eax    ; south
    mov  ebx, col
    dec  ebx
    INVOKE FloodBlast, row, ebx, eax    ; west
    mov  ebx, col
    inc  ebx
    INVOKE FloodBlast, row, ebx, eax    ; east
fb_done:
    ret
FloodBlast ENDP

;---------------------------------------------------------------------
; BfsDistField : breadth-first search from the target cell using an
; EXPLICIT QUEUE (bfsQueue).  Radar towers are obstacles.  Afterwards
; distMap[cell] = number of steps to the target (255 = unreachable).
BfsDistField PROC USES eax ebx ecx edx esi edi, tRow:DWORD, tCol:DWORD
    LOCAL head:DWORD, tail:DWORD, cr:SDWORD, cc:SDWORD, curD:DWORD, k:DWORD
    cld
    mov  edi, OFFSET distMap
    mov  ecx, GRID_SIZE
    mov  al, 255
    rep  stosb

    mov  ebx, OFFSET distMap
    mov  esi, OFFSET bfsQueue
    imul eax, tRow, GRID_W
    add  eax, tCol
    mov  BYTE PTR [ebx + eax], 0
    mov  WORD PTR [esi], ax             ; enqueue target
    mov  head, 0
    mov  tail, 1
bfs_loop:
    mov  eax, head
    cmp  eax, tail
    jae  bfs_done                       ; queue empty
    movzx eax, WORD PTR [esi + eax*2]   ; dequeue
    inc  head
    movzx ecx, BYTE PTR [ebx + eax]
    mov  curD, ecx
    xor  edx, edx
    mov  ecx, GRID_W
    div  ecx                            ; eax = row, edx = col
    mov  cr, eax
    mov  cc, edx
    mov  k, 0
bfs_nbr:
    mov  ecx, k
    movsx eax, BYTE PTR dRow[ecx]
    add  eax, cr
    movsx edx, BYTE PTR dCol[ecx]
    add  edx, cc
    cmp  eax, 0
    jl   bfs_next
    cmp  eax, GRID_H
    jge  bfs_next
    cmp  edx, 0
    jl   bfs_next
    cmp  edx, GRID_W
    jge  bfs_next
    imul eax, eax, GRID_W
    add  eax, edx                       ; neighbour index
    cmp  BYTE PTR [ebx + eax], 255
    jne  bfs_next                       ; already reached
    cmp  BYTE PTR grid[eax], CELL_TOWER
    je   bfs_next                       ; obstacle
    mov  edx, curD
    inc  edx
    mov  BYTE PTR [ebx + eax], dl
    mov  ecx, tail
    mov  WORD PTR [esi + ecx*2], ax     ; enqueue
    inc  tail
bfs_next:
    inc  k
    cmp  k, 4
    jb   bfs_nbr
    jmp  bfs_loop
bfs_done:
    ret
BfsDistField ENDP

;---------------------------------------------------------------------
; BestStep : EAX = index of the neighbouring cell with the smallest
;            distance value (stays put if none is better)
BestStep PROC USES ebx ecx edx esi edi, row:DWORD, col:DWORD
    LOCAL nr:SDWORD, nc:SDWORD
    mov  eax, row
    imul eax, eax, GRID_W
    add  eax, col
    mov  edi, eax                       ; best index
    movzx esi, BYTE PTR distMap[eax]    ; best distance
    xor  ecx, ecx
bs_loop:
    movsx eax, BYTE PTR dRow[ecx]
    add  eax, row
    mov  nr, eax
    movsx eax, BYTE PTR dCol[ecx]
    add  eax, col
    mov  nc, eax
    cmp  nr, 0
    jl   bs_next
    cmp  nr, GRID_H
    jge  bs_next
    cmp  nc, 0
    jl   bs_next
    cmp  nc, GRID_W
    jge  bs_next
    mov  eax, nr
    imul eax, eax, GRID_W
    add  eax, nc
    movzx edx, BYTE PTR distMap[eax]
    cmp  edx, esi
    cmovb esi, edx                      ; conditional moves: no branch
    cmovb edi, eax
bs_next:
    inc  ecx
    cmp  ecx, 4
    jb   bs_loop
    mov  eax, edi
    ret
BestStep ENDP

;---------------------------------------------------------------------
; PickCity : EAX = column of a random city that is still standing
PickCity PROC USES ebx ecx edx esi
    INVOKE LcgRange, NUM_CITIES
    mov  edx, eax
    mov  ecx, NUM_CITIES
    mov  esi, OFFSET grid
pc_loop:
    mov  ebx, edx
    and  ebx, NUM_CITIES - 1
    movzx eax, BYTE PTR cityCols[ebx]
    cmp  BYTE PTR [esi + eax + BASE_Y*GRID_W], CELL_CITY
    je   pc_ret
    inc  edx
    loop pc_loop
    mov  eax, BASE_X                    ; no city left: aim at the launcher
pc_ret:
    ret
PickCity ENDP

END
