; Tables and arithmetic for hostile fire.
; Arctangent of n/32 in 256ths of a turn.
aim_octant
 dta 0,1,3,4,5,6,8,9,10,11,12,13,15,16,17,18,19,20,21,22,23,24,25,25,26,27,28,29,29,30,31,31,32
; Lengthen (A=0) or shorten (A=255) the velocity of shot X by a sixteenth.
scale_shot
 sta turn_sign
 lda bdx,x
 ldy missile_vx_rem,x
 jsr signed_sixteenth
 adc missile_vx_rem,x
 sta missile_vx_rem,x
 lda step_sign,y
 adc bdx,x
 sta bdx,x
 lda bdy,x
 ldy missile_vy_rem,x
 jsr signed_sixteenth
 adc missile_vy_rem,x
 sta missile_vy_rem,x
 lda step_sign,y
 adc bdy,x
 sta bdy,x
 rts
; Round the 8.8 value in A and Y to a sixteenth, with turn_sign applied. The result
; is in A and Y, and the carry completes a negation in the caller's addition.
signed_sixteenth
 :4 asl
 sta tmp
 tya
 :4 lsr
 ora tmp
 adc #0
 eor turn_sign
 tay
 lda turn_sign
 cmp #1
 tya
 rts
