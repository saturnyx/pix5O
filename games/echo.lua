-- script.lua — ECHO demo (Simon-style memory game)
--
-- Runs once per frame (~60 fps). The Lua state persists between frames,
-- so all game state lives in globals (seq, phase, score, ...).
--
-- Watch the pads flash in a growing sequence, then repeat it.
--
-- Controls:
--   W / D / S / A   Up / Right / Down / Left pad
--   or click a pad directly
--   click the bar   start / restart
--
-- Layout (7x7):        . U U U .      Center 3x3 is a status light:
--                      L . . . R        Navy      = watch
--                      L . C . R        Peach     = your turn
--                      L . . . R        Cream     = nice, round cleared
--                      . D D D .        DustyRose = game over
--                  (corners stay dark)

t = (t or 0) + 1
best = best or 0

local SIZE = 7
local LIT = "Cream"

-- Pads: key, idle color, and the rectangle of cells they cover.
local PADS = {
	{ key = "w", color = "SlatePurple", r0 = 0, r1 = 1, c0 = 2, c1 = 4 }, -- up
	{ key = "d", color = "DustyRose", r0 = 2, r1 = 4, c0 = 5, c1 = 6 }, -- right
	{ key = "s", color = "Terracotta", r0 = 5, r1 = 6, c0 = 2, c1 = 4 }, -- down
	{ key = "a", color = "Orange", r0 = 2, r1 = 4, c0 = 0, c1 = 1 }, -- left
}

-- Intro scroller: a tiny 3x5 pixel font for the word ECHO.
local FONT = {
	E = { "111", "100", "110", "100", "111" },
	C = { "011", "100", "100", "100", "011" },
	H = { "101", "101", "111", "101", "101" },
	O = { "111", "101", "101", "101", "111" },
}
local TITLE = "ECHO"
local TITLE_COLORS = { "SlatePurple", "DustyRose", "Terracotta", "Orange" }

-- Build the scrolling strip once: a list of columns, each mapping
-- display row (1..5) -> color.
if not strip then
	strip = {}
	local function blank()
		strip[#strip + 1] = {}
	end
	for _ = 1, SIZE do
		blank()
	end
	for i = 1, #TITLE do
		local glyph = FONT[TITLE:sub(i, i)]
		local color = TITLE_COLORS[(i - 1) % #TITLE_COLORS + 1]
		for col = 1, 3 do
			local column = {}
			for row = 1, 5 do
				if glyph[row]:sub(col, col) == "1" then
					column[row] = color
				end
			end
			strip[#strip + 1] = column
		end
		blank() -- gap between letters
	end
	for _ = 1, SIZE - 1 do
		blank()
	end
end

-- Which pad (1..4) covers this cell? nil for corners and center.
local function pad_at(row, col)
	for i, p in ipairs(PADS) do
		if row >= p.r0 and row <= p.r1 and col >= p.c0 and col <= p.c1 then
			return i
		end
	end
	return nil
end

-- Game flow ---------------------------------------------------------------

-- Frames a pad stays lit / dark between flashes during playback.
-- Both shrink as the sequence grows, so later rounds feel faster.
local function lit_frames()
	return math.max(14, 30 - #seq)
end

local function gap_frames()
	return math.max(6, 14 - math.floor(#seq / 2))
end

local function start_show(wait)
	phase = "show"
	show_i = 1
	show_on = false
	show_timer = 0
	show_wait = wait
end

local function new_game()
	seq = { math.random(1, 4) }
	score = 0
	in_i = 1
	flash_pad = nil
	flash_timer = 0
	msg = ""
	msg_timer = 0
	start_show(50)
end

if not phase then
	new_game()
	phase = "title"
end

-- Input -------------------------------------------------------------------

-- Keys and clicks must always be consumed, whatever the phase.
local pressed = nil
for i, p in ipairs(PADS) do
	if interact.take_key(p.key) and not pressed then
		pressed = i
	end
end

local clicked_any = false
for row = 0, SIZE - 1 do
	for col = 0, SIZE - 1 do
		if interact.take_cell(row, col) then
			clicked_any = true
			local i = pad_at(row, col)
			if i and not pressed then
				pressed = i
			end
		end
	end
end
local bar = interact.take_text()

if phase == "title" then
	if pressed or clicked_any or bar then
		new_game()
	end
elseif phase == "over" then
	-- Clicks restart (not keys, so a frantic last keypress can't skip the result).
	if clicked_any or bar then
		new_game()
	end
elseif phase == "input" and pressed then
	flash_pad = pressed
	flash_timer = 14
	if pressed == seq[in_i] then
		in_i = in_i + 1
		if in_i > #seq then
			-- Round cleared: score it, grow the sequence, replay.
			score = #seq
			best = math.max(best, score)
			seq[#seq + 1] = math.random(1, 4)
			msg = "Nice! Round " .. score
			msg_timer = 50
			start_show(50)
		end
	else
		best = math.max(best, score)
		phase = "over"
	end
end

-- Simulation (sequence playback) --------------------------------------------

if phase == "show" then
	if show_wait > 0 then
		show_wait = show_wait - 1
	else
		show_timer = show_timer + 1
		if show_on then
			if show_timer >= lit_frames() then
				show_on = false
				show_timer = 0
				show_i = show_i + 1
			end
		else
			if show_i > #seq then
				phase = "input"
				in_i = 1
			elseif show_timer >= gap_frames() then
				show_on = true
				show_timer = 0
			end
		end
	end
end

-- Rendering ---------------------------------------------------------------

if phase == "title" then
	-- Attract mode: "ECHO" scrolling right to left, one column per 5 frames.
	local offset = math.floor(t / 5) % #strip
	for col = 0, SIZE - 1 do
		local column = strip[(offset + col) % #strip + 1]
		for row = 0, SIZE - 1 do
			display.set_cell(row, col, column[row] or "Midnight")
		end
	end
	display.set_text("ECHO - press any key", "Midnight")
else
	display.clear()

	if flash_timer > 0 then
		flash_timer = flash_timer - 1
	end
	if msg_timer > 0 then
		msg_timer = msg_timer - 1
	end

	-- Pads.
	local blink = math.floor(t / 20) % 2 == 0
	for i, p in ipairs(PADS) do
		local color = p.color
		if phase == "over" then
			-- Game over: pads pulse between dim and bright.
			color = blink and p.color or "Navy"
		elseif (phase == "show" and show_on and seq[show_i] == i) or (flash_timer > 0 and flash_pad == i) then
			color = LIT
		end
		for row = p.r0, p.r1 do
			for col = p.c0, p.c1 do
				display.set_cell(row, col, color)
			end
		end
	end

	-- Center status light.
	local center = "Navy"
	if phase == "over" then
		center = "DustyRose"
	elseif msg_timer > 0 then
		center = "Cream"
	elseif phase == "input" then
		center = "Peach"
	end
	for row = 2, 4 do
		for col = 2, 4 do
			display.set_cell(row, col, center)
		end
	end

	-- Bar reflects the game state.
	if phase == "over" then
		display.set_text("Game over! Score " .. score .. ", best " .. best .. " - click to restart", "DustyRose")
	elseif msg_timer > 0 then
		display.set_text(msg, "Terracotta")
	elseif phase == "show" then
		display.set_text("Watch... Round " .. #seq, "Navy")
	else
		display.set_text("Your turn - " .. in_i .. "/" .. #seq, "SlatePurple")
	end
end
