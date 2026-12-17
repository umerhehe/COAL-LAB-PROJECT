; =====================================================================
;  rng.asm  -  own Linear Congruential Generator (seeded attack waves)
;      state(n+1) = state(n) * 1664525 + 1013904223   (mod 2^32)
; =====================================================================
INCLUDE defs.inc
PUBLIC LcgSeed, LcgNext, LcgRange

.code
;---------------------------------------------------------------------
LcgSeed PROC, seedVal:DWORD
    mov  eax, seedVal
    mov  rngState, eax
    ret
LcgSeed ENDP

;---------------------------------------------------------------------
; LcgNext : returns a 24-bit pseudo random number in EAX
LcgNext PROC USES ecx edx
    mov  eax, rngState
    mov  ecx, LCG_A
    mul  ecx                    ; EDX:EAX = state * A   (low 32 bits kept)
    add  eax, LCG_C
    mov  rngState, eax
    shr  eax, 8                 ; low bits of an LCG are weak -> drop them
    ret
LcgNext ENDP

;---------------------------------------------------------------------
; LcgRange : EAX = random value in [0, limit-1]
LcgRange PROC USES ecx edx, limit:DWORD
    call LcgNext
    mov  ecx, limit
    jecxz lr_zero               ; guard against division by zero
    xor  edx, edx
    div  ecx
    mov  eax, edx               ; remainder
    ret
lr_zero:
    xor  eax, eax
    ret
LcgRange ENDP

END
