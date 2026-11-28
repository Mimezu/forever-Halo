# Halo: pad in the window (plan)

One window, `HaloOptions`: side tabs Rings / Options / Styles, two layouts (A, B), footer Layout A|B and Close.
Attach `MimezuPad` to it and to `HaloPlacer`. The ring itself (Ring.lua, Secure.lua), the Settings page
(Launch.lua, a Blizzard panel) and key capture are not touched.

| Where | D-pad | A | B | X | Y | L2 / R2 |
|---|---|---|---|---|---|---|
| Rings: list | rows (folders, rings) | select / open folder | close window | – | – | previous / next ring ("Ring") |
| Rings: editor | Name skipped (edit box); Only this character, Duplicate (A) / ... (B), Key, Gamepad, Style | click | close window | – | – | as above |
| Rings: ring canvas | slots around the +, spatial | slot: select; +: Add menu | close window | – | slot: Remove (its right-click) | as above |
| Rings: slice detail | Earlier, Later, Edit macro, Remove | click | close window | – | – | as above |
| Rings: Spacing | one value row | – | close window | – | – | as above |
| Options | segments, checks, Place / Reset, Open Halo key; Size is one value row | click | close window | – | – | none (pass on) |
| Styles | 5 previews, Use as default, D: Blue / Class / Custom, gem | replay / click | close window | – | – | none |
| Popup (Add, Style, B's ...) | its rows | item: use; submenu row: open | close the top level only | – | – | none |
| Macro editor | Save, Cancel (edit boxes skipped) | click | Cancel | – | – | none |
| Another character's ring | Copy here, Copy for everyone, Delete ring + the list | click | close window | – | – | as above |
| Placer | – | Done | Done (as its right-click) | – | – | none |

L1 / R1: the three tabs, wrapping. No row has X or R3. Side tabs and the title bar X are `padSkip`.

## Halo-side hooks
- `busy`: a key capture is on (`K.Capturing()` or the window key's, needs an `H.WindowKeyCapturing()`),
  a ring is open, or Blizzard's `ColorPickerFrame` is shown (Custom colour).
- `close`: `userClose = true; frame:Hide()` (else the spellbook rule reopens it).
- `popup`: the deepest shown popup level, else the macro editor if shown. `back`: none (one level).
- Value rows: `Stepper` / `StepGroup` get one frame over `- value +` with `padNudge`; `- +` get `padSkip`.
- `pad:Rescope()` on popup open / close, macro editor, foreign bar, layout switch, tab change.

## Library needs
1. **Close a popup our way**: `closePopup(frame)` (Halo closes one submenu level, or all + its catcher).
2. **Focus back to the opener** when a popup closes (the +, Style...), not the page's first control.
3. **`MimezuPad.Collect(root, out)`** exported, so a `controls` provider can scan part of a page
   (another character's ring: the list + the bar, not the locked editor under it).
4. **Pad cursor**: with `IsGamePadCursorControlEnabled()` on, the cursor moving puts the ring to sleep,
   then A only wakes it and the cursor's click is lost. Pass on asleep presses in cursor mode.
5. Later: a `padMove(dir)` hook taking all four D-pad directions (the placer moving with the D-pad).

## Differences from the contract (not changed)
- Key capture records any pad button, B too: no pad way to cancel or clear (Esc / Backspace only).
- While the window has the pad, a ring bound to the D-pad, A, B, X, Y, L1 or R1 does not open.
- Edit boxes (ring name, macro text) are out of the ring: names still need the keyboard.
- Remove on Y deletes a slice in one press, as right-click does today.
