# Changelog

## 0.9.53 — 2026-12-06

- **Copy all rings**: on another character's ring, copies every ring of theirs to this character (keys kept unless taken here, nested rings follow the copies)
- A character without a surname keeps its rings under its own key, so two such characters never share them
- For other addons: `Halo.OwnerKey()` and `Halo.CopyOwnedRings(fromOwnerKey)`

## 0.9.52 — 2026-12-06

- **Lighter rebuilds.** Loot, gear, zone and mount changes keep the last mount and pet lists; keyboard chords stop rebinding every key
- **Pole swap** reads the bags only when they change
- Rune colour drag, Rings tab and window keys do less while idle
- A menu opened in a fight no longer swallows keys

## 0.9.51 — 2026-12-06

- **Stick released: Use catches quick let-goes again.** A release with the stick still reading as out now counts as letting go unless the stick sits on a slice border (hesitating or turning)

## 0.9.50 — 2026-12-06

- **Stick released: Use no longer fires while you hold the stick.** Hesitating on the border of two slices used one; now only letting go uses. If a let-go is ever missed, A uses the slice

## 0.9.49 — 2026-12-06

- **Gamepad Companion layers pass through.** L2 + R2 on a ring's button (R3) runs Companion's action there, not the R2 ring. Same for L2 or R2 when Halo has no ring for it

## 0.9.48 — 2026-12-03

- **The ring shows the slice it uses.** With a pad on and the mouse: after the stick picked a slice, the ring highlighted the mouse's slice but used the stick's
- Opening a nested ring clears the old slice's tooltip
- **B cancels** setting the Open Halo key on the pad
- **This character** (was "Only this character")
- Lighter ring builds; login safe from a fault in the shared fishing file; reset keeps the pole swap

## 0.9.47 — 2026-11-29

- **R2 switches a ring's layer without the gamepad interface too.** An open ring turned the game's pad cursor on, and with that cursor R2 is a mouse left click (R1 a right click), so R2 clicked instead of switching. A ring opened from the pad now keeps the pad cursor off while it is open

## 0.9.46 — 2026-11-29

- **Mounts** show in a ring again while you cannot ride right now (indoors, swimming), dimmed. Before, a ring built indoors had no mounts until it was next rebuilt. Mounts this character cannot have stay hidden
- **A mount slice summons** as the Mounts window does (it cast the mount's spell, which did nothing); on that mount it dismounts

## 0.9.45 — 2026-11-28

- **The pad in the Halo window**, as in Gamepad Companion's: D-pad moves a gold ring, A picks, B goes back (a submenu, the macro editor, then the window), L1 / R1 the tabs, L2 / R2 the previous / next ring, Y removes a slot (its right-click), left / right step Spacing and Size. Out of combat only. Key capture, the rings and their buttons, the Open Halo key and the pad in the spellbook / macro windows are as before. MimezuPad.lua, shared with our other addons. docs/PAD.md

## 0.9.44 — 2026-11-28

- **Addons** in the Add menu: a slice opens one of our own addons' main window (Companion Journal, My journal, Gamepad Companion, Frame Gambit, BindCards...), as its slash command does. Name and icon from the addon. Loaded addons only. MimezuAddons.lua, the same list as Gamepad Companion's

## 0.9.42 — 2026-11-25

- Ring keys stay bound and are only rewritten, never all cleared and bound again: rebinding could pick up another addon's leftover gamepad function (Mute ran Focus UI)

## 0.9.41 — 2026-11-21

- **Trinket 1** and **Trinket 2** in **+** › Automatic: a slice that uses whatever trinket you wear in that slot, with its icon and cooldown (like Gamepad Companion's)

## 0.9.40 — 2026-11-20

- Fixed: a pad button held when a ring opened, then let go, raised an error ("Cannot call restricted closure from insecure code") instead of going back to the ring

## 0.9.39 — 2026-11-20

- Open Halo keycap shares the key tables with the ring keycaps
- Loot, mounts and zones no longer rebind ring keys or rebuild rings when nothing changed

## 0.9.38 — 2026-11-20

- Fixed: hold R2, press R3, let both go: the R2 ring stayed on screen but the R3 ring's slice was used. A ring opened on a layer (second button held first) now stays that ring until it closes

## 0.9.37 — 2026-11-20

- Fixed: hold R2, press R3, use a slice: Blizzard's bar stayed on its R2 page after R2 was let go. A pad button already held when a ring opens is no longer bound by the ring, so its release reaches the game. Once let go, the ring takes it back (at once out of combat, at the next ring input in combat), and a layer button let go returns to the opening ring

## 0.9.36 — 2026-11-20

- Fixed: Blizzard's R2 bar stopped switching. A gamepad chord's second button (R2, L1...) no longer runs through Halo's relay: holding it, then pressing the ring's button, is read from the pad itself at the press, so R2 and L1 stay the game's own. Keyboard chords keep the relay

## 0.9.35 — 2026-11-20

- **Fishing pole**, a new slice (**+** › Fishing pole): one press puts your best fishing pole from the bags in your hands, the next puts back the weapons you held (main hand and off hand). Several poles: the best you can use. No pole: a short note, nothing else happens
- The swap is shared with Gamepad Companion (Choose › Quick use › Fishing pole): one file, `MimezuFishing.lua`, ships in both addons and the newest copy loaded runs. Each addon remembers your weapons per character, so either works alone
- It works in combat too: the macro's conditions (`[equipped:Fishing Poles]`) pick the way at the press. Its pole and weapons are re-read when your bags or hands change, out of combat
