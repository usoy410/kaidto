# Crayon asset review

Create and review one asset at a time. Version filenames instead of replacing
approved drawings. Raw sources live here; exported review sprites live under
`assets/sprites/characters/player/crayon/review/`. Review sprites are not yet
wired into gameplay.

## 001 — Kaidto, idle, down

- Status: awaiting visual review.
- Source: `characters/kaidto/idle_down/kaidto_idle_down_v001.png` (1254 × 1254).
- Runtime review: `assets/sprites/characters/player/crayon/review/kaidto_idle_down_v001.png` (128 × 128, transparent PNG).
- Source generated with OpenAI image generation from the user's supplied Kaidto
  visual style guide; runtime copy exported with Lanczos downsampling.
- Warm crayon texture, cream shirt, red neckerchief, brown shorts and sandals.
- Frame matches the existing player's 128 × 128 frame dimensions. Visible body
  scale and ground alignment must be checked when integrating the approved art.
- Intended foot anchor: approximately (64, 116) in the review texture. For a
  centered Sprite2D, offset approximately (0, -52) places feet at the node origin;
  do not inherit the old sprite's position and offset blindly.
- Future character artwork uses four facing directions; movement retains free
  diagonals. Only the down idle pose exists in this review.
- Next asset is selected after feedback; do not generate the remaining set yet.
