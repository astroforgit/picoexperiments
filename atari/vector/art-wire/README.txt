KOSMOTRONIK | Wire obstacles | Job 027

comparison.png rows in order: outline only, GLASS (recommended), truss. Columns: claw, trio, trefoil, long. Each source mock-up is also a native 320x200 PNG. Same tunnel in all twelve, taken from a running game in scratch emulator memory with wall bits mapped back to base colours. Geometry is a design study, not a hitbox change.

Choose row 2. At 0.4 s, the gap must be the one place where unbroken full-brightness blue wires are visible. A transparent outline loses figure/ground at the vanishing point. Truss adds false paths where ribs meet spokes. Reserve diagonal braces for a sustained rail only. No offset duplicate wall. One bright core on the safe boundary, plus a parallel saturated line 1 px INSIDE the solid side. Use the existing bright disc rim for the hub. A long wall alone gets a rear cap joined to its near vertices. Clip ribs to the solid mask. On trefoil, cut the union of holes before lighting the edge, never run circles through the aperture.

Line calls (near, excluding cheap masked circle rims). Claw/trio/trefoil/long:
outline 10/12/0/16, glass 19/21/12/21, truss 24/24/24/22. Long also spends 8 far lines for its rear cap, so don't also draw a full second hazard there. Other far walls use outline row only (10/12/rim). Drop third mesh entirely. Maximum 36 calls. For glass claw, 8 outer chords, 2 sides doubled, 7 ribs. Trio: 2 outer chords + two doubled sides + one rib per slice. Trefoil: 12 short spokes and cheap 3px rims. Keep current fill masks. If facets differ from circular collision, use the actual cheap circular rim instead of an inscribed chord. Long mock shows a continuous shaded band; if face budget is tight, keep existing long-wall fill and draw only the two extreme rails and one intermediate seam.

Direct screen RGB, no extra neon gain on these. Order: near outline, far outline (also rib), glass over black.
0 #ff6098 #ac2356 #2b0615
1 #27ffd2 #139785 #04291f
2 #ff7654 #b33a29 #2b0d08
3 #52caff #2679b4 #071c30
4 #ff8354 #b94630 #2e1008
5 #ff63bc #b52e79 #2d0820
6 #ff6982 #b02e58 #2b0916
7 #47ddff #217fa8 #062535
8 #e990ff #9a42c5 #230c32
9 #48ffd6 #159980 #062b24

Palette math: near solid = glass + .36 * base, clamp. Far solid = .55 * glass + .65 * base. Core = 85% white + 15% near RGB (#ffe6ee in mock). Preserve thin white core even in monochrome. At overlaps, near core > near outline > far edge seen through near glass > ordinary wire. No expensive blur. Keep HUD and ship last.
