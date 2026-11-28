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
Legend words: Pick, Back, Remove (Y), Tabs, Rings (L2 / R2). It sits on the footer line; the Styles hint
hides while it shows.

## Halo-side hooks
- `busy(button)`, every press passes on: a key capture is on (a ring's or the window key's), a ring
  is open, `ColorPickerFrame` is shown, the spellbook / talents / macro window is open (you drag from
  those; the game's pad moves in them), or the button opens a ring here (its key, a chord's first
  button) or the Halo window (`H.OpensSomething`, tested). Rings open exactly as before.
- `close`: `userClose = true; frame:Hide()` (else the spellbook rule reopens it).
- `popup`: the deepest shown popup level, else the macro editor if shown. `back`: none (one level).
- Value rows: `Stepper` / `StepGroup` get one frame over `- value +` with `padNudge`; `- +` get `padSkip`.
- No `pad:Rescope()` calls: the library looks again after each press (a popup or the macro editor
  opening or closing, a tab, L2 / R2). A layout switch or the foreign bar keeps the focus on what
  was pressed.
- B on a submenu: back to its row; on the first level the menu closes (`padBack` false) and the
  focus goes back to what opened it. L2 / R2 only when there is a ring to step to.

- Each popup level has `padBack` (one level closes). The `controls` provider is `MimezuPad.Collect`
  minus what a shown overlay covers (another character's ring: its bar, not the locked editor).
- L2 / R2: `H.StepRing` (tested), the list's order, closed folders left out, wrapping.

## From the library (v2)
`padBack`, focus back to the opener, `Collect`, gamepad cursor mode. Not tonight: `padMove`
(the placer moving with the D-pad), so the placer has A / B only.

## Differences from the contract (not changed)
- Key capture records any pad button, B too: no pad way to cancel or clear (Esc / Backspace only).
- Edit boxes (ring name, macro text) are out of the ring: names still need the keyboard.
- Remove on Y deletes a slice in one press, as right-click does today.
