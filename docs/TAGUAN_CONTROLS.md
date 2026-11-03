# Tagutaguan: identify before tagging

When you are the seeker:

1. Finish counting. The flashlight is locked off until “HANAP NA!”; the F key,
   touch button and direct power setters all obey this lock.
2. Aim toward a visible hider. A gold ground ring marks the person selected by
   your aim. Unknown hiders' name labels stay hidden.
3. Hold **Kilalanin / Identify**, drag to a character portrait, and release.
   The portraits show all unresolved participants, including those still hidden;
   the list does not reveal their location or automatically choose the answer.
4. A correct name starts the existing race to the base. It does not catch the
   hider immediately. Touch/Interact can tag an identified hider within the normal
   contact distance, with walls and bush concealment still respected.

A wrong name shows feedback and applies a two-second retry cooldown. Releasing
outside the portraits, pressing Escape/right-click, losing app focus, losing
sight of the selected hider, or leaving the seeking phase cancels the drag. Touch
input tracks the initiating finger so another finger on movement controls cannot
submit a guess. The world continues moving while you choose.

![Native identification popup](art/crayon/taguan_identify_drag.png)

Hiders can still use their flashlight during an NPC seeker's count. Counting
locks are released on seeking, cancellation, round completion and scene cleanup.
NPC seekers continue their existing automatic sight/identification behavior.

Invited friends walk when fetching peers or following a walking/stationary
player. Catch-up sprinting requires the player to actually run and be more than
240 px away. In-round hiding, pursuit, stamina and base-running speeds are unchanged.
The NPC sensing cone remains functional but its debug-style polygon is off by
default, leaving the actual flashlight beam as the visible cone.

Implementation is split between `TaguanIdentification` (validation and aim),
`TaguanIdentifyControl` (mouse/touch drag lifecycle), and `TaguanPortraitCards`
(native handwritten UI with existing character sprites). The preview is generated
by `tools/art/preview_taguan_identify.gd`.

Tests cover wrong/correct guesses, no automatic identification/contact bypass,
name concealment, drag cancellation, touch ownership, counting power locks,
invitation walking/catch-up, and existing contact, hiding, round-series, lighting,
curfew and multi-base navigation rules. Real-device touch feel still needs playtesting.

## Compact HUD

Hold Kilalanin to reveal small face cards above the action controls. Each card
contains only the existing character's cropped head and name; drag onto a card
and release to identify. The highlighted card is the current selection. There
is no shared panel or instruction text, and release outside still cancels.
Portraits use cached AtlasTexture crops of south-facing idle art, with no new
character assets. Four cards occupy approximately 274×80 logical pixels.

Round 1/3 stays at top-center. Nakatago, Ligtas and the current Taya's name stack
vertically near the right edge. Counting remains visible while active; chants,
role guidance and result announcements clear after a few seconds. Existing
round-result controls and gameplay rules are unchanged.

Stamina sits at top-right in a wooden frame with a plain strength-arm icon,
percentage, and Lakas/Pagod feedback. It still fades away when full. Pause uses
plain crayon bars without a medallion, retaining its 64 px touch target and Esc
shortcut. Identify retains its 76 px wooden action button.

Raw icon masters live in `assets/raw/crayon/ui`; 256×256 runtime textures live
in `assets/ui/crayon`. Rebuild them with `tools/art/export_hud_buttons.sh`.
