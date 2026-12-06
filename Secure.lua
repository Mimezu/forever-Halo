-- Secure core. Everything that must work in combat happens in the restricted environment:
-- opening a ring on its key, finding the pointed slice (mouse or gamepad stick), and
-- performing it through one SecureActionButton. The visible ring (Ring.lua) only follows.
--
-- Flow
--   ring key down  -> open (at the cursor, or the screen centre in the gamepad interface)
--   ring key up    -> pointing at a slice: use it.  In the middle: the ring stays open
--                     (a gamepad hold closes it).
--   while open     -> left click / gamepad confirm uses the pointed slice, number keys use a
--                     slice directly, right click / gamepad cancel goes back or closes,
--                     Escape or the ring key again closes.
-- Ring contents change only out of combat (Compile); in combat the last build stays.

local _, H = ...

local header = CreateFrame("Frame", "HaloHeader", nil, "SecureHandlerBaseTemplate")
local button = CreateFrame("Button", "HaloButton", nil, "SecureActionButtonTemplate")
local keys = CreateFrame("Frame", "HaloKeys", nil, "SecureFrameTemplate")
local binds = CreateFrame("Frame", "HaloBindings")
-- Second-button-first chords (hold R2, then press R3): the second button runs through this relay,
-- which does what the button did before and, while it is held, points the base button at the
-- chord ring (bindings on chordKeys).
local relay = CreateFrame("Button", "HaloRelay", nil, "SecureActionButtonTemplate")
relay:RegisterForClicks("AnyDown", "AnyUp")
local chordKeys = CreateFrame("Frame", "HaloChordKeys", nil, "SecureFrameTemplate")

-- The button covers the screen while a ring is open: it catches clicks, and its rect is
-- the coordinate space for pointing. It is invisible.
button:SetFrameStrata("FULLSCREEN_DIALOG")
button:SetAllPoints(WorldFrame)
button:RegisterForClicks("AnyUp", "AnyDown")
button:EnableMouse(true)
-- SecureFrameTemplate lets clicks fall through to the world; a ring click must not.
if button.SetPropagateMouseClicks then pcall(button.SetPropagateMouseClicks, button, false) end
button:Hide()

header:SetFrameRef("button", button)
header:SetFrameRef("keys", keys)
header:SetFrameRef("chordKeys", chordKeys)

header:Execute([[
    RINGS, OPT, stack = newtable(), newtable(), newtable()
    BTN, keys = self:GetFrameRef("button"), self:GetFrameRef("keys")
    chordKeys, SECONDS, PADSECONDS = self:GetFrameRef("chordKeys"), newtable(), newtable()
    -- Pad buttons the open ring binds -> their index in GetGamePadState().buttons. One already
    -- held when the ring opens (R2 held, then R3) stays the game's own until it is let go:
    -- its release must reach the game (Blizzard's R2 bar would stay on its R2 page).
    PADIDX, gameHeld = newtable(), newtable()
    -- Gamepad Companion's actions on a ring key's trigger layers Halo has no ring for
    -- ("p<id>" -> layer -> macro): hold L2 + R2, press R3 runs Companion's, not R2's ring.
    -- PADLT / PADRT: the triggers' indexes in GetGamePadState().buttons.
    PASS, PADLT, PADRT = newtable(), nil, nil
    active, sticky, held, cx, cy = nil, false, nil, 0.5, 0.5
    -- The pointing stick's direction keys held right now (u, d, l, r), whether the stick
    -- pointed while this ring was open (a release only counts after that).
    aimHeld, aimArmed = newtable(), false
    ATTRS = newtable("type", "spell", "item", "macro", "macrotext", "toy", "equipmentset", "unit")

    SetKeys = [==[
        keys:ClearBindings()
        local r = RINGS[active]
        if not r then return end
        keys:SetBindingClick(true, "ESCAPE", BTN, "close")
        for i = 1, #r.confirm do
            local c = r.confirm[i]
            if not gameHeld[c] then keys:SetBindingClick(true, c, BTN, "use") end
        end
        if r.padCancel and not gameHeld[r.padCancel] then keys:SetBindingClick(true, r.padCancel, BTN, "back") end
        -- Layers: the opening ring's chord buttons (R3 ring, R3 + L1 ring...). Bound last, so
        -- they replace a confirm or cancel on the same button.
        local root = layerRoot and RINGS[layerRoot]
        if root and root.layers then
            for btn, cid in pairs(root.layers) do
                if not gameHeld[btn] then keys:SetBindingClick(true, btn, BTN, "y" .. cid) end
            end
        end
        -- Keep / use on release: the stick's directions are real bindable keys
        -- (PADRSTICKUP...). Each time the stick enters or leaves one, "aim<dir>" reads the
        -- angle; a release with the stick near the middle means it was let go.
        if OPT.stickKeys then
            keys:SetBindingClick(true, OPT.stickKeys .. "UP", BTN, "aimu")
            keys:SetBindingClick(true, OPT.stickKeys .. "DOWN", BTN, "aimd")
            keys:SetBindingClick(true, OPT.stickKeys .. "LEFT", BTN, "aiml")
            keys:SetBindingClick(true, OPT.stickKeys .. "RIGHT", BTN, "aimr")
        end
        if OPT.numbers then
            for i = 1, r.n < 10 and r.n or 10 do
                local key = tostring(i % 10)
                keys:SetBindingClick(true, key, BTN, "s" .. i)
                for m = 1, #r.mods do keys:SetBindingClick(true, r.mods[m] .. key, BTN, "s" .. i) end
            end
        end
    ]==]

    Open = [==[
        local rid = ...
        local r = RINGS[rid]
        if not r then return false end
        if r.n == 0 then owner:CallMethod("OnRingEmpty", rid); return false end
        if active then owner:Run(Close) end
        active, sticky, held = rid, false, nil
        layerRoot = r.layers and rid or nil
        layerLocked = nil
        chordKeys:ClearBindings()
        wipe(gameHeld); gameHeldAny = false
        local st = GetGamePadState()
        local bt = st and st.buttons
        if bt then
            for key, idx in pairs(PADIDX) do
                if bt[idx] then gameHeld[key], gameHeldAny = true, true end
            end
        end
        stickyPick = nil
        aimCount = 0
        wipe(aimHeld); aimArmed = false
        wipe(stack)
        -- The full-screen click catcher is only for the mouse. In the gamepad interface it
        -- stays hidden: a clickable full-screen frame switches the gamepad to cursor control
        -- (the camera stick then moves a cursor for seconds after the ring closes). Binding
        -- clicks still reach the hidden button, and the stick picks the slice.
        if not OPT.padUI then BTN:Show() end
        local x, y
        if OPT.at == "cursor" and not OPT.padUI then x, y = BTN:GetMousePosition() end
        if not x then
            if OPT.padUI then x, y = OPT.padX, OPT.padY else x, y = OPT.cX, OPT.cY end
        end
        cx, cy = x, y
        owner:Run(SetKeys)
        owner:CallMethod("OnRingOpen", rid, cx, cy)
        return true
    ]==]

    Close = [==[
        local used = ...
        if not active then return end
        local was = active
        active, sticky, held, layerRoot, layerLocked = nil, false, nil, nil, nil
        stickyPick = nil
        wipe(aimHeld); aimArmed = false
        wipe(stack)
        wipe(gameHeld); gameHeldAny = false
        keys:ClearBindings()
        BTN:Hide()
        owner:CallMethod("OnRingClose", was, used, lastInput, aimCount or 0)
    ]==]

    -- Pointed slice: a tilted gamepad stick wins, else the mouse (not in the gamepad UI).
    Pick = [==[
        local r = RINGS[active]
        if not r or r.n == 0 then return nil end
        local dx, dy
        if IsGamePadEnabled() or OPT.padUI then
            local st = GetGamePadState()
            local s = st and st.sticks and st.sticks[OPT.stick]
            if s and s.len and s.len >= OPT.padDead then dx, dy = s.x, s.y end
            -- Sticky selection (option): the last slice the stick pointed at. Set by the
            -- visible ring out of combat, by Aim (the stick's direction keys) in combat.
            if not dx and stickyPick and stickyPick <= r.n then return stickyPick end
        end
        if not dx then
            if OPT.padUI then return nil end
            local x, y = BTN:GetMousePosition()
            if not x then return nil end
            local _, _, w, h = BTN:GetRect()
            dx, dy = (x - cx) * w, (y - cy) * h
            if dx * dx + dy * dy < r.dead * r.dead then return nil end
        end
        local full = 2 * math.pi
        local seg = full / r.n
        local i = floor(((math.atan2(dx, dy) + seg / 2) % full) / seg) + 1
        if i > r.n then i = 1 end
        return i
    ]==]

    Aim = [==[
        local r = RINGS[active]
        if not r or r.n == 0 then return end
        aimCount = (aimCount or 0) + 1   -- (debug log: do the stick's direction keys still arrive?)
        local st = GetGamePadState()
        local s = st and st.sticks and st.sticks[OPT.stick]
        -- A direction key means the stick just crossed the game's own threshold, so its angle
        -- is already a clear direction: read it at any tilt (not only past 20%). The game
        -- presses a direction at about 0.25 tilt, within 60 degrees either side of it.
        if not (s and s.len and s.len > 0.05) then return end
        local full = 2 * math.pi
        local seg = full / r.n
        local i = floor(((math.atan2(s.x, s.y) + seg / 2) % full) / seg) + 1
        if i > r.n then i = 1 end
        if i ~= stickyPick then
            stickyPick = i
            owner:CallMethod("OnStickyPick", i)
        end
    ]==]

    Use = [==[
        local i, down = ...
        local r = RINGS[active]
        local s = r and r[i]
        if not s then return false end
        if s.ring then return owner:Run(Switch, s.ring) end
        if not s.attr then owner:Run(Close); return false end
        for k = 1, #ATTRS do self:SetAttribute(ATTRS[k], nil) end
        for k, v in pairs(s.attr) do self:SetAttribute(k, v) end
        self:SetAttribute("useOnKeyDown", down and true or false)
        owner:Run(Close, i)
        return "LeftButton"
    ]==]

    Switch = [==[
        local rid = ...
        local r = RINGS[rid]
        if not r or r.n == 0 or rid == active then return false end
        stack[#stack + 1] = active
        active, sticky = rid, true
        stickyPick, aimArmed = nil, false
        owner:Run(SetKeys)
        owner:CallMethod("OnRingSwitch", rid, false)
        return false
    ]==]

    Back = [==[
        local n = #stack
        if n == 0 then return owner:Run(Close) end
        active, sticky = stack[n], true
        stack[n] = nil
        stickyPick, aimArmed = nil, false
        owner:Run(SetKeys)
        owner:CallMethod("OnRingSwitch", active, true)
    ]==]

    -- A layer button held (y<id>): that ring takes over; let go: back to the opening ring.
    -- Opened on a layer (second button held first: hold R2, press R3): that ring is the one
    -- asked for, so it stays until closed (layerLocked).
    Layer = [==[
        local cid, down = ...
        if not layerRoot then return end
        local target = down and cid or layerRoot
        if not down and (active ~= cid or layerLocked) then return end
        local r = RINGS[target]
        if not r or r.n == 0 or target == active then return end
        wipe(stack)
        active = target
        stickyPick, aimArmed = nil, false
        owner:Run(SetKeys)
        owner:CallMethod("OnRingSwitch", target, not down)
    ]==]

    -- A button held since the ring opened, now let go: the game had its release, so the ring
    -- takes it again. A layer button let go: back to the opening ring.
    Reclaim = [==[
        if not active or not gameHeldAny then return end
        local st = GetGamePadState()
        local bt = st and st.buttons
        if not bt then return end
        local root = layerRoot and RINGS[layerRoot]
        local changed, back
        gameHeldAny = false
        for key in pairs(gameHeld) do
            local idx = PADIDX[key]
            if not (idx and bt[idx]) then
                gameHeld[key] = nil
                changed = true
                local cid = root and root.layers and root.layers[key]
                if cid and active == cid then back = cid end
            else
                gameHeldAny = true
            end
        end
        if back and not layerLocked then owner:Run(Layer, back, false)
        elseif changed then owner:Run(SetKeys) end
    ]==]

    -- The open ring is this one, or was opened from it (nested rings).
    Owns = [==[
        local rid = ...
        if active == rid or layerRoot == rid then return true end
        for k = 1, #stack do
            if stack[k] == rid then return true end
        end
        return false
    ]==]
]])

header:WrapScript(button, "OnClick", [[
    local b = button
    -- A ring key pressed on a trigger layer Companion has an action for and Halo no ring:
    -- Companion's action, at the press (as a slice used on the press)
    local pass = down and not active and PASS[b]
    if pass then
        local st = GetGamePadState()
        local bt = st and st.buttons
        local lt = bt and PADLT and bt[PADLT] and true or false
        local rt = bt and PADRT and bt[PADRT] and true or false
        local layer = (lt and rt and "both") or (lt and "lt") or (rt and "rt")
        local text = layer and pass[layer]
        if text then
            for k = 1, #ATTRS do self:SetAttribute(ATTRS[k], nil) end
            self:SetAttribute("type", "macro")
            self:SetAttribute("macrotext", text)
            self:SetAttribute("useOnKeyDown", true)
            lastInput = b .. " " .. layer
            return "LeftButton"
        end
    end
    -- A gamepad chord's second button already held (hold R2, press R3): read from the pad
    -- itself at the press, so the second button stays the game's own (R2's bar keeps working)
    local ps = PADSECONDS[b]
    if ps then
        local st = GetGamePadState()
        local bt = st and st.buttons
        if bt then
            for i = 1, #ps do
                local e = ps[i]
                local idx = e[1]
                if bt[idx] then b = e[2]; break end
            end
        end
    end
    -- Any input while open: first take back the buttons let go since the ring opened.
    if active and gameHeldAny then owner:Run(Reclaim) end
    lastInput = b   -- how the ring was closed (debug log)
    -- The base button while a chord's second button is held: the base ring, on that layer.
    local wBase, wChord = strmatch(b, "^w(%d+)_(%d+)$")
    local chordLayer
    if wBase then b, chordLayer = "p" .. wBase, tonumber(wChord) end
    local rid = tonumber(strmatch(b, "^r(%d+)$"))
    local pad = tonumber(strmatch(b, "^p(%d+)$"))
    -- /click HaloButton t<id> LeftButton true (the ring's macro, e.g. on a gamepad bar
    -- combination slot): a macro sends no release, so it always works like tap mode.
    local macroTap = tonumber(strmatch(b, "^t(%d+)$"))
    -- Tap mode (gamepad buttons): a tap opens the ring and it stays open; the next tap
    -- uses the pointed slice, or closes the ring when nothing is pointed. Release does nothing.
    -- Another ring's button opens that ring instead.
    if macroTap or (pad and OPT.padTap) then
        pad = macroTap or pad
        if not down then return false end
        if active and owner:Run(Owns, pad) then
            -- Stick released: Use. Letting go of the stick is what uses a slice, so the ring's
            -- button closes it without using anything: the way to cancel after pointing.
            if OPT.padRelease then owner:Run(Close); return false end
            local i = owner:Run(Pick)
            if i then return owner:RunFor(self, Use, i, true) end
            owner:Run(Close)
            return false
        end
        if owner:Run(Open, pad) then
            sticky = true
            owner:CallMethod("OnRingSticky", pad)
            if chordLayer then owner:Run(Layer, chordLayer, true); layerLocked = true end
        end
        return false
    end
    rid = rid or pad
    if rid then
        if down then
            -- The ring's key again closes a ring that stays open; another ring's key opens
            -- that ring (Open closes the current one).
            if active and sticky and owner:Run(Owns, rid) then owner:Run(Close); return false end
            if owner:Run(Open, rid) then
                held = rid
                if chordLayer then owner:Run(Layer, chordLayer, true); layerLocked = true end
            end
            return false
        end
        if held ~= rid or not active then return false end
        held = nil
        local i = owner:Run(Pick)
        owner:CallMethod("OnRingRelease", i or 0)
        -- Gamepad hold: let go with nothing pointed closes (tap mode keeps rings open).
        if not i and pad then
            owner:Run(Close)
            return false
        end
        if not i then
            sticky = true
            owner:CallMethod("OnRingSticky", active)
            return false
        end
        return owner:RunFor(self, Use, i, false)
    end
    if not active then return false end
    if b == "LeftButton" then
        if down then return false end
        local i = owner:Run(Pick)
        if not i then owner:Run(Close); return false end -- click in the middle closes
        return owner:RunFor(self, Use, i, false)
    elseif b == "use" then
        if not down then return false end
        local i = owner:Run(Pick)
        if not i then return false end
        return owner:RunFor(self, Use, i, true)
    elseif b == "RightButton" or b == "back" then
        if down then owner:Run(Back) end
        return false
    elseif b == "close" then
        if down then owner:Run(Close) end
        return false
    end
    -- The pointing stick entered (down) or left (up) one of its four directions.
    local dir = strmatch(b, "^aim([udlr])$")
    if dir then
        local st = GetGamePadState()
        local s = st and st.sticks and st.sticks[OPT.stick]
        local len, x, y = s and s.len or 0, s and s.x or 0, s and s.y or 0
        -- Use on release (option): use the slice the stick pointed at once it is let go.
        -- A direction is let go in two ways, and where the stick points tells them apart:
        --   sideways  the stick is still out (0.9+) and sits at the edge of that direction's
        --             zone (55+ degrees off it): turning around the edge, or a key
        --             flickering on the border of two slices while the thumb rests or
        --             hesitates there. Still pointing: never a use. (Seen in game: every
        --             such release read 60-65 degrees off, at full tilt.)
        --   let go    the stick is back toward the middle, or still reads as out and well
        --             inside that direction (the reading lags the key: a quick let-go).
        -- The game sends only ONE release per press when two directions are held (a
        -- diagonal), so the first release on the way back to the middle decides.
        -- If no release comes when the stick is let go, the ring stays open on the slice:
        -- A uses it, B cancels.
        -- The key release is a real input, so the button can still cast or use an item
        -- here, in combat too.
        local along = dir == "u" and y or dir == "d" and -y or dir == "l" and -x or x
        local pointing = not down and len >= 0.9 and along < 0.57 * len
        if down then
            aimHeld[dir], aimArmed = true, true
        else
            aimHeld[dir] = nil
        end
        -- The direction is read when a key is pressed (the stick just crossed the game's
        -- threshold) and when one is let go while the stick is still well out (turning
        -- around the edge), never on the way back to the middle, where it can drift.
        if down or len >= 0.5 then owner:Run(Aim) end
        local held = (aimHeld.u and "u" or "") .. (aimHeld.d and "d" or "") .. (aimHeld.l and "l" or "") .. (aimHeld.r and "r" or "")
        local result, use = "", nil
        if not down and OPT.padRelease then
            local r = RINGS[active]
            if pointing then result = "still pointing (" .. (held ~= "" and held or "-") .. ")"
            elseif not aimArmed then result = "not used: no pointing since the ring opened"
            elseif not (stickyPick and r and stickyPick <= r.n) then result = "not used: no slice"
            else result, use = "use slice " .. stickyPick, stickyPick end
        end
        owner:CallMethod("OnAim", dir, down, len, x, y, result)
        if use then
            aimArmed = false
            return owner:RunFor(self, Use, use, false)
        end
        return false
    end
    local layer = tonumber(strmatch(b, "^y(%d+)$"))
    if layer then
        owner:Run(Layer, layer, down)
        return false
    end
    local si = tonumber(strmatch(b, "^s(%d+)$"))
    if si then
        if not down then return false end
        return owner:RunFor(self, Use, si, true)
    end
    if down then owner:Run(Close) end
    return false
]])

-- A chord's second button (the mouse button is the key's name): held, the base button opens
-- the chord ring; let go, it opens its own ring again. Then the button's own action runs.
header:WrapScript(relay, "OnClick", [[
    local bases = SECONDS[button]
    if bases and not active then
        for base, click in pairs(bases) do
            if down then chordKeys:SetBindingClick(true, base, BTN, click)
            else chordKeys:ClearBinding(base) end
        end
    end
]])

-- Sticky selection: the visible ring tells the secure side which slice the stick last
-- pointed at. Only possible out of combat (Execute on a protected frame).
function H.SetStickyPick(i)
    if InCombatLockdown() then return false end
    header:Execute("stickyPick = " .. (tonumber(i) and tostring(math.floor(i)) or "nil"))
    return true
end

-- Callbacks into the visible ring -----------------------------------------------------------
-- A pad button held when the ring opened is the game's own until let go. Out of combat this
-- watcher hands it back to the ring right at the release; in combat the ring's next input does.
local padIndex = {}      -- pad button -> index in the pad state's buttons (set by Compile)
local heldAtOpen = {}
-- Out of combat only. Execute runs it secure; a Click from here would not (insecure caller).
function H.ReclaimHeld()
    if InCombatLockdown() then return false end
    header:Execute("owner:Run(Reclaim)")
    return true
end
local watcher = CreateFrame("Frame")
watcher:Hide()
watcher:SetScript("OnUpdate", function(self)
    local st = C_GamePad and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState()
    local bt = st and st.buttons or {}
    local any, let = false, false
    for key in pairs(heldAtOpen) do
        if bt[padIndex[key]] then any = true else heldAtOpen[key] = nil; let = true end
    end
    if let then H.ReclaimHeld() end
    if not any then self:Hide() end
end)

function header:OnRingOpen(rid, x, y)
    wipe(heldAtOpen)
    local st = C_GamePad and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState()
    local bt = st and st.buttons
    if bt then
        for key, idx in pairs(padIndex) do
            if bt[idx] then heldAtOpen[key] = true; watcher:Show() end
        end
    end
    H.Fire("open", rid, x, y)
end
function header:OnRingClose(rid, used, input, aims) wipe(heldAtOpen); watcher:Hide(); H.Fire("close", rid, used, input, aims) end
function header:OnRingSwitch(rid, back) H.Fire("switch", rid, back) end
function header:OnRingSticky(rid) H.Fire("sticky", rid) end
function header:OnStickyPick(i) H.Fire("stickypick", i) end
function header:OnAim(dir, down, len, x, y, result) H.Fire("aim", dir, down, len, x, y, result) end
-- /halo debug: what the ring key release saw (stick tilt, the slice chosen).
function header:OnRingRelease(slice)
    if not H.debug then return end
    local st = C_GamePad and C_GamePad.GetDeviceMappedState and C_GamePad.GetDeviceMappedState()
    local parts = {}
    for i, stick in ipairs(st and st.sticks or {}) do
        local name = C_GamePad.StickIndexToConfigName and C_GamePad.StickIndexToConfigName(i - 1) or i
        parts[#parts + 1] = ("%s %.2f (x %.2f y %.2f)"):format(tostring(name), stick.len or 0, stick.x or 0, stick.y or 0)
    end
    H.Log(("release: slice %s | reading stick %s | %s"):format(slice > 0 and slice or "none (ring stays open)",
        tostring(H.stickName), #parts > 0 and table.concat(parts, "; ") or "no gamepad state"))
end

function header:OnRingEmpty(rid)
    local ring = H.GetRing(rid)
    UIErrorsFrame:AddMessage((ring and ring.name or "Ring") .. ": empty", 1, 0.82, 0)
end

-- Compile -------------------------------------------------------------------------------------

-- Ring radius in ring units; shared with Ring.lua so pointing matches the picture.
-- spread (per-ring Spacing) only moves slices apart; the middle dead zone uses spread 1.
H.SPREAD_MIN, H.SPREAD_MAX = 0.8, 2
function H.RingRadius(n, spread)
    local spacing = 50
    local r = math.max(58, math.floor(n * spacing / (2 * math.pi) + 0.5))
    spread = math.max(H.SPREAD_MIN, math.min(H.SPREAD_MAX, tonumber(spread) or 1))
    return math.floor(r * spread + 0.5)
end

-- A saved screen position (fractions 0..1), clamped so the ring stays on screen.
function H.Position(key)
    local p = H.db.options[key]
    local default = key == "padPos" and { 0.78, 0.42 } or { 0.5, 0.5 }
    if type(p) ~= "table" or not tonumber(p[1]) or not tonumber(p[2]) then return default end
    local function c(v) return math.max(0.05, math.min(0.95, tonumber(v))) end
    return { c(p[1]), c(p[2]) }
end

local function Q(v)
    if type(v) == "number" then return tostring(v) end
    if type(v) == "boolean" then return v and "true" or "false" end
    return string.format("%q", tostring(v))
end

-- Index of a stick ("Movement" / "Camera") in GetGamePadState().sticks. Shared with Ring.lua.
local function StickIndex(name)
    if C_GamePad and C_GamePad.StickIndexToConfigName then
        for i = 1, 4 do
            local ok, config = pcall(C_GamePad.StickIndexToConfigName, i - 1)
            if ok and config == name then return i end
        end
    end
    return name == "Movement" and 1 or 2
end
H.StickIndex = StickIndex

function H.IsGamepadInterface()
    return C_InputInterfaceStyle and C_InputInterfaceStyle.GetCurrentStyle and Enum and Enum.InputDeviceInterfaceType
        and C_InputInterfaceStyle.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad or false
end

local function KeyOrNil(key)
    return type(key) == "string" and key ~= "" and key or nil
end

-- A gamepad chord "PADRSTICK+PADLSHOULDER": the ring on the first button, the second held.
function H.SplitChord(key)
    if type(key) ~= "string" then return nil end
    return key:match("^([^+]+)%+([^+]+)$")
end

-- The ring's keys, keyboard and gamepad, without holes. (ipairs({ key, padKey }) stops at
-- the first nil, which left gamepad-only rings unbound.)
local function RingKeys(ring)
    local out = {}
    if KeyOrNil(ring.key) then out[#out + 1] = ring.key end
    if KeyOrNil(ring.padKey) then out[#out + 1] = ring.padKey end
    return out
end
H.RingKeys = RingKeys

local CONFIRM = { "PAD1", "PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER" }
local EMULATE = { SHIFT = "GamePadEmulateShift", CTRL = "GamePadEmulateCtrl", ALT = "GamePadEmulateAlt" }

-- "SHIFT"/"CTRL"/"ALT" if this gamepad button is set as that modifier in the game's settings.
function H.EmulatedModifier(button)
    for mod, cvar in pairs(EMULATE) do
        local set = GetCVar and GetCVar(cvar)
        if set and set ~= "" and set ~= "NONE" and set == button then return mod end
    end
end

local function BaseKey(key) return type(key) == "string" and key:match("([^-]+)$") or nil end

local function ConfirmButtons(ring)
    local skip = {}
    for _, key in ipairs(RingKeys(ring)) do
        if type(key) == "string" then
            skip[BaseKey(key)] = true
            for mod, cvar in pairs(EMULATE) do
                if key:find(mod .. "-", 1, true) then
                    local button = GetCVar and GetCVar(cvar)
                    if button and button ~= "" and button ~= "NONE" then skip[button] = true end
                end
            end
        end
    end
    local out = {}
    for _, button in ipairs(CONFIRM) do
        if not skip[button] then out[#out + 1] = button end
    end
    return out
end
H.ConfirmButtons = ConfirmButtons

local function Modifiers(key)
    local mods = {}
    if type(key) == "string" then
        local prefix = key:match("^(.*%-).+$")
        if prefix then mods[1] = prefix end
    end
    return mods
end

H.live = {}          -- ring id -> concrete slices, as compiled (what the ring shows)
H.stickName = "Camera"

-- The ring keys of the last build: key -> "r<id>" (keyboard/mouse) or "p<id>" (gamepad).
local ringBindings = {}
-- Chord second buttons run through HaloRelay: key -> the /click that does what it did before
-- (nil: Halo can't pass it on, so the key is left alone and only base-first works).
local relayKeys, relayInfo = {}, {}
H.relayInfo = relayInfo   -- (status, tests)
local BAR_FRAMES = { ACTIONBUTTON = "ActionButton", MULTIACTIONBAR1BUTTON = "MultiBarBottomLeftButton",
    MULTIACTIONBAR2BUTTON = "MultiBarBottomRightButton", MULTIACTIONBAR3BUTTON = "MultiBarRightButton",
    MULTIACTIONBAR4BUTTON = "MultiBarLeftButton" }
-- What a key does, as a /click line; "" when it does nothing; nil when it can't be passed on.
local function ClickFor(action)
    if action == nil or action == "" then return "" end
    local frameName, mouse = action:match("^CLICK ([^:]+):(.+)$")
    if not frameName then
        local bar, n = action:match("^(%u[%u%d]-BUTTON)(%d+)$")
        frameName, mouse = bar and BAR_FRAMES[bar] and (BAR_FRAMES[bar] .. n), "LeftButton"
    end
    if not frameName or frameName == "HaloRelay" or not _G[frameName] then return nil end
    -- The relay acts once, on press or on release as the action bars do; the /click tells the
    -- button which one it is.
    local downFlag = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown") and " true" or ""
    return ("/click %s %s%s"):format(frameName, mouse, downFlag)
end

-- Blizzard's gamepad panels (crafting: R3 "Set Amount") put their buttons on a binding stack
-- above the core set (ping on R3...). While a panel there uses a ring's button, the ring lets
-- it go; when the panel closes the ring takes it back. Empty "block" bindings and sets that
-- act as part of the core don't count.
local yielded = {}
H.yieldedKeys = yielded
local function BindingStack()
    local shared = GamepadSharedUtility
    local m = shared and shared.InputBindingManager
    return m and type(m.bindingSetStack) == "table" and m or nil
end
local function PanelUses(key)
    local m = BindingStack()
    if not m then return nil end
    for _, set in ipairs(m.bindingSetStack) do
        if not set.treatBindsAsCore and set.GetBinding then
            local ok, binding = pcall(set.GetBinding, set, key)
            if ok and type(binding) == "table" and binding.type ~= "InputAxisBinding"
                and not (binding.type == "InputButtonBinding" and (binding.buttonToClick or "") == "") then
                return set.name or "a Blizzard panel"
            end
        end
    end
end

-- Each key written in place (which also puts it back on top); only a key no longer wanted is
-- let go; never all cleared and rebound. A key let go and bound again can be handed back another
-- addon's cleared gamepad function with it (the game reuses the record): Mute ran Companion's
-- Focus UI after this cleared and rebound it (GPC trace 2026-11-25). A record kept is never
-- handed anything
local bound = {}   -- key -> "button:click" written on binds
local function BindKey(key, button, click)
    if button then
        SetOverrideBindingClick(binds, true, key, button, click)
        bound[key] = button .. ":" .. click
    elseif bound[key] then
        SetOverrideBinding(binds, true, key, nil)
        bound[key] = nil
    end
end
local function ApplyRingKeys()
    local before = {}
    for key, info in pairs(relayInfo) do before[key] = info.action end
    wipe(yielded)
    wipe(relayInfo)
    local want = {}
    local count = 0
    for key, click in pairs(ringBindings) do
        local panel = PanelUses(key)
        if panel then
            yielded[key] = panel
        else
            want[key] = { "HaloButton", click }
            count = count + 1
        end
    end
    for key in pairs(relayKeys) do
        if not ringBindings[key] and not PanelUses(key) then
            local action = GetBindingAction and GetBindingAction(key, true) or ""
            -- (our own relay still on the key: what it passed on before)
            if action == "CLICK HaloRelay:" .. key then action = before[key] or "" end
            local macro = ClickFor(action)
            relayInfo[key] = { action = action, macro = macro }
            if macro then
                relay:SetAttribute("*type-" .. key, macro ~= "" and "macro" or nil)
                relay:SetAttribute("*macrotext-" .. key, macro ~= "" and macro or nil)
                want[key] = { "HaloRelay", key }
            end
        end
    end
    -- A key no longer passed on: its relay attributes go too (the key is unbound below).
    for key in pairs(before) do
        if not (relayInfo[key] and relayInfo[key].macro) then
            relay:SetAttribute("*type-" .. key, nil)
            relay:SetAttribute("*macrotext-" .. key, nil)
        end
    end
    for key in pairs(bound) do if not want[key] then BindKey(key) end end
    for key, w in pairs(want) do BindKey(key, w[1], w[2]) end
    return count
end

-- Re-check when a panel's bindings come or go (after Blizzard has bound them).
local function PanelKeysChanged()
    local changed = false
    for key in pairs(ringBindings) do
        if (PanelUses(key) ~= nil) ~= (yielded[key] ~= nil) then changed = true; break end
    end
    if not changed then return end
    -- (its own job name: one shared with ReassertRingKeys was replaced by that one in combat)
    H.OutOfCombat("panelRingKeys", function()
        local count = ApplyRingKeys()
        if H.debug then
            local names = {}
            for key, panel in pairs(yielded) do names[#names + 1] = key .. " to " .. tostring(panel) end
            H.Log(("panel bindings changed: %d ring keys bound%s"):format(count,
                #names > 0 and (", left to Blizzard: " .. table.concat(names, ", ")) or ""))
        end
    end)
end
local stackHooked = false
local function HookBindingStack()
    local m = BindingStack()
    if stackHooked or not m then return end
    stackHooked = true
    local function Soon() C_Timer.After(0, PanelKeysChanged) end
    for _, method in ipairs({ "AddBindingSet", "RemoveSet", "ClearBindings" }) do
        if type(m[method]) == "function" then hooksecurefunc(m, method, Soon) end
    end
end
H.HookBindingStack = HookBindingStack   -- (tests)

-- Blizzard's gamepad interface binds its own core actions (ping on R3, autorun on L3, the two
-- menu buttons) as priority override bindings owned by UIParent: at login, at a moment that
-- varies, and again whenever one of its gamepad panels closes. On a button with two such
-- bindings the most recent one wins, so a ring on R3 could lose it after a reload until the
-- next rebuild. Put the ring keys back on top right after Blizzard binds one of them (its
-- in-panel bindings use SetOverrideBindingClick and are left alone). Binding is blocked in
-- combat, so a rebind there waits for the end of the fight.
local reassertQueued = false
local function ReassertRingKeys()
    reassertQueued = false
    H.OutOfCombat("reassertRingKeys", function()
        -- Only when Blizzard really took one (every rebind makes the game update all bars).
        local taken
        for key, click in pairs(ringBindings) do
            if not yielded[key] and GetBindingAction and GetBindingAction(key, true) ~= "CLICK HaloButton:" .. click then taken = key; break end
        end
        for key, info in pairs(relayInfo) do
            if info.macro and GetBindingAction and GetBindingAction(key, true) ~= "CLICK HaloRelay:" .. key then taken = key; break end
        end
        if not taken then return end
        local count = ApplyRingKeys()
        if H.debug then H.Log(("Blizzard took %s: %d ring keys put back on top"):format(taken, count)) end
    end)
end
hooksecurefunc("SetOverrideBinding", function(owner, _, key, action)
    if owner ~= UIParent or type(action) ~= "string" or action == "" or not (ringBindings[key] or relayKeys[key]) then return end
    if not reassertQueued then
        reassertQueued = true
        C_Timer.After(0, ReassertRingKeys)
    end
end)

-- The last build's restricted script and ring keys. Loot, mounts and zones recompile with
-- nothing changed; skip the rebind (it refreshes every bar) and the re-execute then.
local lastScript, lastKeySig, lastBound = nil, nil, 0
function H.ForgetCompile()
    lastScript, lastKeySig = nil, nil
    if H.ForgetScans then H.ForgetScans() end   -- (/halo rebuild reads the bags and journals again)
end

local function KeySignature()
    local list = {}
    for key, click in pairs(ringBindings) do list[#list + 1] = key .. "=" .. click end
    for key in pairs(relayKeys) do list[#list + 1] = key .. "=relay" end
    table.sort(list)
    return table.concat(list, ";")
end

-- A chord's second key (relay) that ApplyRingKeys would now write differently: a panel took or
-- gave it back, another binding is on top, or the action it passes on reads otherwise (the
-- ActionButtonUseKeyDown setting). One not passed on yet is looked at again on every build.
local function RelayKeysStale()
    for key in pairs(relayKeys) do
        if not ringBindings[key] then
            local info = relayInfo[key]
            if PanelUses(key) then
                if info then return true end
            elseif not (info and info.macro) then
                return true
            elseif not GetBindingAction or GetBindingAction(key, true) ~= "CLICK HaloRelay:" .. key
                or ClickFor(info.action) ~= info.macro then
                return true
            end
        end
    end
    return false
end

-- Same test as PanelKeysChanged and ReassertRingKeys: rebind only when something moved.
-- (Keyboard chords used to rebind on every build: each rebind updates every action bar.)
local function RingKeysStale(keySig)
    if keySig ~= lastKeySig or RelayKeysStale() then return true end
    for key, click in pairs(ringBindings) do
        if (PanelUses(key) ~= nil) ~= (yielded[key] ~= nil) then return true end
        if not yielded[key] and (not GetBindingAction or GetBindingAction(key, true) ~= "CLICK HaloButton:" .. click) then
            return true
        end
    end
    return false
end

-- A ring on screen (also what the Halo window's pad waits for: the ring's own buttons pass)
function H.RingIsOpen()
    local ringState = H.RingState
    return button:IsShown() or (ringState and ringState.phase ~= nil and ringState.phase ~= "close") or false
end

function H.Compile()
    if InCombatLockdown() then H.OutOfCombat("compile", H.RunCompile); return end
    -- Never swap a ring's contents while it is open: what you see is what you use. The build
    -- waits for the ring to close (see the "close" listener below), not on a timer.
    if H.RingIsOpen() then
        H.compileInfo.waiting = true
        return
    end
    H.compileInfo.waiting = nil
    local o = H.db.options
    local scale = tonumber(o.scale) or 1
    H.stickName = o.stick == "left" and "Movement" or "Camera"
    local lines = {
        "wipe(RINGS)",
        ("OPT.at = %s; OPT.padUI = %s; OPT.padX = %s; OPT.padY = %s; OPT.cX = %s; OPT.cY = %s; OPT.stick = %d; OPT.padDead = 0.5; OPT.numbers = %s; OPT.padTap = %s; OPT.padRelease = %s; OPT.stickKeys = %s"):format(
            Q(o.openAt), Q(H.IsGamepadInterface()), Q(H.Position("padPos")[1]), Q(H.Position("padPos")[2]),
            Q(H.Position("centerPos")[1]), Q(H.Position("centerPos")[2]), StickIndex(H.stickName),
            Q(o.numberKeys == true), Q(o.padMode == "tap"),
            Q(H.StickRelease() == "use"), Q(o.stick == "left" and "PADLSTICK" or "PADRSTICK")),
        "local r, s",
        "wipe(SECONDS); wipe(PADSECONDS); wipe(PADIDX); wipe(PASS)",
    }
    local function PadIndexOf(key)
        local index = C_GamePad and C_GamePad.ButtonBindingToIndex and C_GamePad.ButtonBindingToIndex(key)
        return index and index + 1 or nil
    end
    lines[#lines + 1] = ("PADLT, PADRT = %s, %s"):format(tostring(PadIndexOf("PADLTRIGGER") or "nil"),
        tostring(PadIndexOf("PADRTRIGGER") or "nil"))
    -- Gamepad Companion's macro for a pad key on a trigger layer (nil: none, or not a plain one)
    local gpc = _G.GamepadCompanionAPI
    local function CompanionMacro(key, layer)
        if type(gpc) ~= "table" or type(gpc.PadLayerMacro) ~= "function" then return nil end
        local ok, text = pcall(gpc.PadLayerMacro, key, layer)
        return ok and type(text) == "string" and text ~= "" and text or nil
    end
    H.passInfo = {}   -- "p<id>" -> layer -> macro (status, tests)
    -- Every pad button an open ring may bind (confirm, back, layer buttons): its pad index.
    wipe(padIndex)
    local function AddPadIndex(key)
        local index = type(key) == "string" and key:match("^PAD") and C_GamePad and C_GamePad.ButtonBindingToIndex
            and C_GamePad.ButtonBindingToIndex(key)
        if index and not padIndex[key] then
            padIndex[key] = index + 1
            lines[#lines + 1] = ("PADIDX[%s] = %d"):format(Q(key), index + 1)
        end
    end
    for _, key in ipairs(CONFIRM) do AddPadIndex(key) end
    AddPadIndex("PAD2")
    for _, ring in ipairs(H.db.rings) do
        local _, second = H.SplitChord(ring.padKey)
        AddPadIndex(second)
    end
    wipe(H.live)
    wipe(ringBindings)
    wipe(relayKeys)
    -- Chord rings: base button -> { second button -> ring id }. Not bound themselves; the
    -- ring on the base button switches to them while it is open.
    local chords = {}
    for _, ring in ipairs(H.db.rings) do
        local base, second = H.SplitChord(ring.padKey)
        if base and H.RingActiveHere(ring) then
            chords[base] = chords[base] or {}
            chords[base][second] = ring.id
        end
    end
    for _, ring in ipairs(H.db.rings) do
        if H.RingActiveHere(ring) then
            local slices = H.ExpandRing(ring)
            H.live[ring.id] = slices
            local n = #slices
            local key, padKey = KeyOrNil(ring.key), KeyOrNil(ring.padKey)
            local chord = H.SplitChord(padKey) ~= nil
            if chord then padKey = nil end
            local dead = math.min(40, math.max(14, H.RingRadius(n) * scale * 0.4))
            local mods = {}
            for _, m in ipairs(Modifiers(key)) do mods[#mods + 1] = Q(m) end
            for _, m in ipairs(Modifiers(padKey)) do mods[#mods + 1] = Q(m) end
            lines[#lines + 1] = ("r = newtable(); RINGS[%d] = r; r.n = %d; r.dead = %s; r.mods = newtable(%s)"):format(
                ring.id, n, Q(dead), table.concat(mods, ","))
            -- Gamepad confirm/cancel, unless the ring itself opens on that button.
            -- Confirm buttons: A, the shoulders and the triggers, except the ring's own key
            -- and any trigger set as a Shift/Ctrl/Alt modifier that the ring's key uses.
            local confirm = {}
            for _, button in ipairs(ConfirmButtons(ring)) do confirm[#confirm + 1] = Q(button) end
            lines[#lines + 1] = "r.confirm = newtable(" .. table.concat(confirm, ",") .. ")"
            if padKey ~= "PAD2" and key ~= "PAD2" then lines[#lines + 1] = 'r.padCancel = "PAD2"' end
            local layers = padKey and chords[padKey]
            -- Trigger layers without a ring of ours: Companion's action on this key, if any
            if padKey and padKey:match("^PAD") then
                local own = layers or {}
                local skip = { lt = own.PADLTRIGGER, rt = own.PADRTRIGGER }
                local click, first = "p" .. ring.id, true
                for _, layer in ipairs({ "lt", "rt", "both" }) do
                    local text = not skip[layer] and CompanionMacro(padKey, layer)
                    if text then
                        if first then lines[#lines + 1] = ("PASS[%s] = newtable()"):format(Q(click)); first = false end
                        lines[#lines + 1] = ("PASS[%s][%s] = %s"):format(Q(click), Q(layer), Q(text))
                        H.passInfo[click] = H.passInfo[click] or {}
                        H.passInfo[click][layer] = text
                    end
                end
            end
            if layers then
                lines[#lines + 1] = "r.layers = newtable()"
                for second, cid in pairs(layers) do
                    lines[#lines + 1] = ("r.layers[%s] = %d"):format(Q(second), cid)
                    -- Second button first: while it is held, the base button opens this ring
                    -- on that layer. A pad button: its held state read from the pad at the
                    -- base button's press (no relay: the game's own R2 / L1 stay untouched).
                    -- A key: through the relay.
                    local index = second:match("^PAD") and C_GamePad and C_GamePad.ButtonBindingToIndex
                        and C_GamePad.ButtonBindingToIndex(second)
                    local click = "p" .. ring.id   -- (the base button's click, bound below)
                    if index and click then
                        lines[#lines + 1] = ("PADSECONDS[%s] = PADSECONDS[%s] or newtable(); PADSECONDS[%s][#PADSECONDS[%s] + 1] = newtable(%d, %s)"):format(
                            Q(click), Q(click), Q(click), Q(click), index + 1, Q("w" .. ring.id .. "_" .. cid))
                    elseif not second:match("^PAD") then
                        relayKeys[second] = true
                        lines[#lines + 1] = ("SECONDS[%s] = SECONDS[%s] or newtable(); SECONDS[%s][%s] = %s"):format(
                            Q(second), Q(second), Q(second), Q(padKey), Q("w" .. ring.id .. "_" .. cid))
                    end
                end
            end
            for i, s in ipairs(slices) do
                lines[#lines + 1] = ("s = newtable(); r[%d] = s"):format(i)
                if s.kind == "ring" then
                    lines[#lines + 1] = ("s.ring = %d"):format(tonumber(s.ringID) or 0)
                else
                    local attr = H.SliceAttributes(s)
                    if attr then
                        lines[#lines + 1] = "s.attr = newtable()"
                        for k, v in pairs(attr) do
                            lines[#lines + 1] = ("s.attr[%s] = %s"):format(Q(k), Q(v))
                        end
                    end
                end
            end
            -- Bound even while empty, so the key never falls back to its normal action.
            -- The gamepad button sends "p<id>" (it may use tap mode), keyboard/mouse "r<id>".
            if key then ringBindings[key] = "r" .. ring.id end
            if padKey and padKey ~= key then ringBindings[padKey] = "p" .. ring.id end
        end
    end
    HookBindingStack()
    local script, keySig = table.concat(lines, "\n"), KeySignature()
    if RingKeysStale(keySig) then lastBound = ApplyRingKeys() end
    if script ~= lastScript then header:Execute(script) end
    lastScript, lastKeySig = script, keySig
    button:SetScale(UIParent:GetEffectiveScale())
    if H.debug then H.Log(("rings built: %d rings, %d keys bound"):format(#H.db.rings, lastBound)) end
    H.Fire("compiled")
end

-- Key conflicts ---------------------------------------------------------------------------------
-- Another addon's top-priority override on the same key beats ours (BindCards does this for
-- its routed keys). GetBindingAction(key, true) returns what the key really does now.
local function DescribeAction(action)
    local frameName = action:match("^CLICK ([^:]+):")
    if frameName then
        if frameName:match("^BindCards") then return "BindCards" end
        return frameName
    end
    local spell = action:match("^SPELL (.+)$")
    if spell then return spell end
    return _G["BINDING_NAME_" .. action] or action
end

-- nil when the key opens this ring; otherwise who has it.
function H.KeyTakenBy(key, ringID)
    if type(key) ~= "string" or key == "" or not GetBindingAction then return nil end
    if H.SplitChord(key) then return nil end   -- chords are not bindings
    if yielded[key] then return nil end        -- lent to a Blizzard panel for now
    local action = GetBindingAction(key, true) or ""
    local own = tonumber(action:match("^CLICK HaloButton:[rp](%d+)$"))
    if own == ringID then return nil end
    local other = own
    if other then
        local ring = H.GetRing(other)
        return "Halo ring " .. (ring and ring.name or other)
    end
    if action == "" then return nil end
    -- Blizzard's own gamepad bindings (InputFunctionBindingButton_*, the gamepad binding
    -- stack) report as the key's action, but Halo's override wins over them in practice.
    if H.IsBlizzardGamepadAction(action) then return nil end
    return DescribeAction(action)
end

-- Blizzard's gamepad core actions (see above): Halo puts its ring keys back over them.
local BLIZZARD_CORE_ACTIONS = { TOGGLEPINGSYSTEM = true, TOGGLEAUTORUN = true, OPENRADIAL = true, TOGGLEUIFOCUS = true }

function H.IsBlizzardGamepadAction(action)
    if type(action) ~= "string" then return false end
    if BLIZZARD_CORE_ACTIONS[action] then return true end
    local frameName = action:match("^CLICK ([^:]+):")
    return frameName ~= nil and (frameName:match("^InputFunctionBindingButton") or frameName:match("^InputButtonBinding")) ~= nil
end

local warned = {}
local function WarnConflicts()
    if not H.db then return end
    for _, ring in ipairs(H.db.rings) do
        if H.RingActiveHere(ring) then
            for _, key in ipairs(RingKeys(ring)) do
                local owner = H.KeyTakenBy(key, ring.id)
                local tag = key and (key .. ">" .. tostring(owner))
                if owner and not warned[tag] then
                    warned[tag] = true
                    H.Print(("%s taken by %s: %s won't open")
                        :format(GetBindingText and GetBindingText(key) or key, owner, ring.name))
                end
            end
        end
    end
end
-- Other addons often rebind right after login or a form change; look a moment later.
H.On("compiled", function() C_Timer.After(2, WarnConflicts) end)
-- A build that waited for the open ring: once it closes.
H.On("close", function()
    if H.compileInfo.waiting then H.RequestCompile(true) end
end)

-- Interface style, UI scale and Blizzard's own gamepad bindings all change what we need.
local watch = CreateFrame("Frame")
-- (Not UPDATE_BINDINGS: our own override bindings fire it, which would loop.)
for _, event in ipairs({ "INPUT_DEVICE_INTERFACE_TRANSITION", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED",
    "ZONE_CHANGED_NEW_AREA", "PLAYER_MOUNT_DISPLAY_CHANGED" }) do
    pcall(watch.RegisterEvent, watch, event)
end
watch:SetScript("OnEvent", function(_, event)
    if not H.db then return end
    -- (none of these change the bags or the mount and pet journals: their last scans stay)
    H.RequestCompile(true)
    if event == "INPUT_DEVICE_INTERFACE_TRANSITION" then
        -- Blizzard installs its gamepad bindings during the switch; bind again after it.
        C_Timer.After(1, H.RequestCompile)
    end
end)
-- Only the options the secure side reads need a rebuild (the others are drawing only, and
-- the rune colour picker fires many times a second).
local SECURE_OPTIONS = { openAt = true, padPos = true, centerPos = true, stick = true, numberKeys = true,
    padMode = true, padRelease = true, scale = true, emoteIcons = true,
    -- (the Open Halo key may free or take a chord's second pad button)
    windowKey = true }
H.On("options", function(key)
    if key == nil or SECURE_OPTIONS[key] then H.RequestCompile() end
end)

-- /halo status: build results, and each ring's slices and keys.
function H.Status()
    H.Print("version", H.version, "| gamepad interface:", H.IsGamepadInterface() and "yes" or "no",
        "| stick:", H.stickName, "| in combat:", InCombatLockdown() and "yes" or "no")
    local info = H.compileInfo or {}
    H.Print(("builds: %d tried, %d ok%s | catcher shown: %s"):format(info.runs or 0, info.ok or 0,
        info.waiting and ", waiting for the open ring to close" or "", button:IsShown() and "yes" or "no"))
    if info.lastError then H.Print("|cffff6040last build error:|r " .. info.lastError) end
    for _, ring in ipairs(H.db.rings) do
        local live = H.live[ring.id]
        local notes = {}
        for _, key in ipairs(RingKeys(ring)) do
            local owner = H.KeyTakenBy(key, ring.id)
            if owner then notes[#notes + 1] = key .. " taken by " .. owner end
        end
        H.Print(("  %s: %d slices, key %s, gamepad %s%s%s"):format(ring.name, live and #live or 0,
            ring.key or "-", ring.padKey or "-", H.RingActiveHere(ring) and "" or " (other character)",
            #notes > 0 and (" |cffff6040(" .. table.concat(notes, "; ") .. ")|r") or ""))
    end
    for key, r in pairs(relayInfo) do
        H.Print(("  %s first: %s"):format(key, r.macro == nil and ("|cffff6040off|r (can't pass on " .. r.action .. ")")
            or r.macro == "" and "on" or ("on, then " .. r.macro)))
    end
end
