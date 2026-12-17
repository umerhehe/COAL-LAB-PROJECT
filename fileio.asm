; =====================================================================
;  fileio.asm  -  pilot profile parsing (string primitives), XOR/ROL
;                 encrypted high-score file (Win32 CreateFile/WriteFile),
;                 bubble sort and name search
; =====================================================================
INCLUDE defs.inc
PUBLIC ParsePilot, UpperStr, Checksum, CryptBuf, SaveScores, LoadScores
PUBLIC AddScore, SortScores, SearchPilot

.code
;---------------------------------------------------------------------
; UpperStr : convert a zero-terminated string to upper case (LODSB/STOSB)
UpperStr PROC USES eax esi edi, pStr:DWORD
    cld
    mov  esi, pStr
    mov  edi, esi
us_loop:
    lodsb
    test al, al
    jz   us_done
    cmp  al, 'a'
    jb   us_store
    cmp  al, 'z'
    ja   us_store
    and  al, 0DFh                       ; clear bit 5 -> upper case
us_store:
    stosb
    jmp  us_loop
us_done:
    ret
UpperStr ENDP

;---------------------------------------------------------------------
; ParsePilot : pilotBuf holds  CALLSIGN:RANK   (e.g.  VIPER:CAPT)
;   REPNE SCASB   -> string length and position of ':'
;   REP MOVSB     -> copy callsign / rank,   REP STOSB -> pad / clear
;   REPE CMPSB    -> match the rank against rankTable
;   EAX = 1 valid, 0 invalid
ParsePilot PROC USES ebx ecx edx esi edi
    cld
    mov  edi, OFFSET pilotBuf
    xor  eax, eax
    mov  ecx, 0FFFFh
    repne scasb                         ; scan for the terminating zero
    mov  ebx, 0FFFEh
    sub  ebx, ecx                       ; ebx = length
    jz   pp_bad

    mov  edi, OFFSET pilotBuf
    mov  ecx, ebx
    mov  al, ':'
    repne scasb
    jne  pp_bad                         ; no colon
    mov  edx, edi
    sub  edx, OFFSET pilotBuf
    dec  edx                            ; edx = callsign length
    jz   pp_bad
    cmp  edx, NAME_LEN - 1
    ja   pp_bad
    sub  ebx, edx
    dec  ebx                            ; ebx = rank length
    cmp  ebx, 2
    jb   pp_bad
    cmp  ebx, 4
    ja   pp_bad

    mov  edi, OFFSET pilotName          ; clear old callsign
    mov  ecx, NAME_LEN
    xor  al, al
    rep  stosb
    mov  esi, OFFSET pilotBuf
    mov  edi, OFFSET pilotName
    mov  ecx, edx
    rep  movsb                          ; copy callsign
    inc  esi                            ; skip ':'
    mov  edi, OFFSET pilotRank
    mov  ecx, ebx
    rep  movsb                          ; copy rank
    mov  ecx, 4
    sub  ecx, ebx
    mov  al, ' '
    rep  stosb                          ; pad rank with blanks to 4 chars
    mov  BYTE PTR [edi], 0
    INVOKE UpperStr, ADDR pilotName
    INVOKE UpperStr, ADDR pilotRank

    xor  eax, eax                       ; look the rank up in the 2D table
pp_rank:
    mov  esi, OFFSET pilotRank
    lea  edi, rankTable[eax*4]
    mov  ecx, 4
    repe cmpsb
    je   pp_found
    inc  eax
    cmp  eax, 4
    jb   pp_rank
    jmp  pp_bad
pp_found:
    mov  rankIdx, eax
    mov  eax, 1
    ret
pp_bad:
    xor  eax, eax
    ret
ParsePilot ENDP

;---------------------------------------------------------------------
; Checksum : EAX = checksum of n bytes (ADD, RCL, XOR, RCR)
Checksum PROC USES ebx ecx esi, pBuf:DWORD, n:DWORD
    mov  esi, pBuf
    mov  ecx, n
    xor  eax, eax
    jecxz ck_done
ck_loop:
    movzx ebx, BYTE PTR [esi]
    add  eax, ebx                       ; sets CF ...
    rcl  eax, 3                         ; ... which RCL pulls in
    xor  eax, 0A5C3E17Bh
    inc  esi
    loop ck_loop
ck_done:
    stc
    rcr  eax, 1
    ret
Checksum ENDP

;---------------------------------------------------------------------
; CryptBuf : in-place XOR / ROL stream cipher
;   encrypt: b = ROL( b XOR key , 3 )     key = ROL(key,1) after each byte
;   decrypt: b = ROR(b,3) XOR key
CryptBuf PROC USES eax ebx ecx esi edi, pBuf:DWORD, len:DWORD, mode:DWORD
    cld
    mov  esi, pBuf
    mov  edi, esi
    mov  ecx, len
    mov  bl, KEY_BYTE
    jecxz cb_done
cb_loop:
    lodsb
    cmp  mode, 0
    jne  cb_dec
    xor  al, bl
    rol  al, 3
    jmp  cb_store
cb_dec:
    ror  al, 3
    xor  al, bl
cb_store:
    stosb
    rol  bl, 1
    loop cb_loop
cb_done:
    ret
CryptBuf ENDP

;---------------------------------------------------------------------
; SaveScores : plaintext = magic | count | 5 records | checksum  -> encrypt
;              -> CreateFile / WriteFile / CloseHandle
SaveScores PROC USES eax ecx esi edi
    LOCAL hFile:DWORD
    cld
    xor  eax, eax
    mov  edi, OFFSET fileBuf
    mov  ecx, SAVE_SIZE
    rep  stosb
    mov  DWORD PTR fileBuf, MAGIC_VAL
    mov  eax, scoreCount
    mov  DWORD PTR fileBuf+4, eax
    mov  esi, OFFSET scores
    mov  edi, OFFSET fileBuf + FB_DATA
    mov  ecx, MAX_SCORES * SIZEOF HISCORE
    rep  movsb
    INVOKE Checksum, ADDR fileBuf, FB_CHK
    mov  DWORD PTR fileBuf+FB_CHK, eax
    INVOKE CryptBuf, ADDR fileBuf, SAVE_SIZE, 0

    INVOKE CreateFile, ADDR fileName, GENERIC_WRITE, 0, 0, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0
    cmp  eax, INVALID_HANDLE_VALUE
    je   sv_done
    mov  hFile, eax
    INVOKE WriteFile, hFile, ADDR fileBuf, SAVE_SIZE, ADDR bytesIO, 0
    INVOKE CloseHandle, hFile
sv_done:
    ret
SaveScores ENDP

;---------------------------------------------------------------------
; LoadScores : EAX = 0 no file, 1 loaded, 2 corrupt / tampered
LoadScores PROC USES ecx esi edi
    LOCAL hFile:DWORD
    mov  scoreCount, 0
    INVOKE CreateFile, ADDR fileName, GENERIC_READ, 0, 0, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0
    cmp  eax, INVALID_HANDLE_VALUE
    je   ld_none
    mov  hFile, eax
    mov  bytesIO, 0
    INVOKE ReadFile, hFile, ADDR fileBuf, SAVE_SIZE, ADDR bytesIO, 0
    INVOKE CloseHandle, hFile
    cmp  bytesIO, SAVE_SIZE
    jne  ld_bad
    INVOKE CryptBuf, ADDR fileBuf, SAVE_SIZE, 1
    cmp  DWORD PTR fileBuf, MAGIC_VAL
    jne  ld_bad
    INVOKE Checksum, ADDR fileBuf, FB_CHK
    cmp  eax, DWORD PTR fileBuf+FB_CHK
    jne  ld_bad
    mov  eax, DWORD PTR fileBuf+4
    cmp  eax, MAX_SCORES
    ja   ld_bad
    mov  scoreCount, eax
    cld
    mov  esi, OFFSET fileBuf + FB_DATA
    mov  edi, OFFSET scores
    mov  ecx, MAX_SCORES * SIZEOF HISCORE
    rep  movsb
    mov  eax, 1
    ret
ld_bad:
    mov  scoreCount, 0
    mov  eax, 2
    ret
ld_none:
    xor  eax, eax
    ret
LoadScores ENDP

;---------------------------------------------------------------------
; AddScore : insert (pilotName, score, wave) if it makes the top 5
AddScore PROC USES eax ebx ecx esi edi, finalScore:DWORD, finalWave:DWORD
    cmp  scoreCount, MAX_SCORES
    jae  as_full
    mov  ebx, scoreCount
    inc  scoreCount
    jmp  as_write
as_full:
    mov  ebx, MAX_SCORES - 1            ; compare against the lowest entry
    imul eax, ebx, SIZEOF HISCORE
    lea  esi, scores[eax]
    mov  ecx, finalScore
    cmp  ecx, (HISCORE PTR [esi]).hs_score
    jbe  as_done
as_write:
    imul eax, ebx, SIZEOF HISCORE
    lea  edi, scores[eax]
    mov  esi, OFFSET pilotName
    mov  ecx, NAME_LEN
    cld
    rep  movsb                          ; edi now points at hs_score
    mov  eax, finalScore
    mov  [edi], eax
    mov  eax, finalWave
    mov  [edi+4], eax
    call SortScores
as_done:
    ret
AddScore ENDP

;---------------------------------------------------------------------
; SortScores : bubble sort, highest score first.  Records are swapped
;              dword by dword with XCHG.
SortScores PROC USES eax ebx ecx edx esi edi
    LOCAL lim:DWORD
    mov  ecx, scoreCount
    cmp  ecx, 2
    jb   ss_done
    dec  ecx
    mov  lim, ecx                       ; comparisons per pass = count-1
ss_outer:
    xor  ebx, ebx
ss_inner:
    imul eax, ebx, SIZEOF HISCORE
    lea  esi, scores[eax]
    lea  edi, [esi + SIZEOF HISCORE]
    mov  eax, (HISCORE PTR [esi]).hs_score
    cmp  eax, (HISCORE PTR [edi]).hs_score
    jae  ss_noswap
    mov  edx, SIZEOF HISCORE / 4
ss_swap:
    mov  eax, [esi]
    xchg eax, [edi]
    mov  [esi], eax
    add  esi, 4
    add  edi, 4
    dec  edx
    jnz  ss_swap
ss_noswap:
    inc  ebx
    cmp  ebx, lim
    jb   ss_inner
    dec  ecx
    jnz  ss_outer
ss_done:
    ret
SortScores ENDP

;---------------------------------------------------------------------
; SearchPilot : linear search with REPE CMPSB.  EAX = index or -1
SearchPilot PROC USES ebx ecx esi edi, pName:DWORD
    xor  ebx, ebx
sp_loop:
    cmp  ebx, scoreCount
    jae  sp_none
    imul eax, ebx, SIZEOF HISCORE
    lea  esi, scores[eax]
    mov  edi, pName
    mov  ecx, NAME_LEN
    cld
    repe cmpsb
    je   sp_found
    inc  ebx
    jmp  sp_loop
sp_found:
    mov  eax, ebx
    ret
sp_none:
    mov  eax, -1
    ret
SearchPilot ENDP

END
