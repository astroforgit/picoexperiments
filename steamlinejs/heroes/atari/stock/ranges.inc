; A preview uses the same free-cell predicate as the native path finder.
; Reuse its queue only while waiting for input, never during the AI's turn.
.local battle
.proc preview
        ldx #41
        lda #0
?clear  sta path_seen,x
        dex
        bpl ?clear
        lda cursor_cell
        cmp #42
        jcs ?done
        jsr unit_at
        bcc ?done
        lda unit_team,x
        beq ?done
        ldy unit_type,x
        lda type_move,y
        sta limit
        lda unit_cell,x
        sta path_queue
        mva #0 path_head
        sta path_depth
        mva #1 path_tail
?pop    ldx path_head
        cpx path_tail
        beq ?done
        lda path_depth,x
        cmp limit
        bcs ?done
        adc #1
        sta depth
        mva path_queue,x path_cell
        inc path_head
        mva #5 path_dir
?walk   ldx path_dir
        lda path_cell
        jsr get_neighbour
        cmp #42
        bcs ?next
        tax
        ldy path_seen,x
        bne ?next
        jsr is_open
        bcc ?next
        ldx lookup_cell
        mva #1 path_seen,x
        ldy path_tail
        txa
        sta path_queue,y
        mva depth path_depth,y
        inc path_tail
?next   dec path_dir
        bpl ?walk
        jmp ?pop
?done   rts
limit   dta 0
depth   dta 0
.endp
.endl
