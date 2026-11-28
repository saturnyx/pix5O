-- script.lua — CROSS demo (Frogger-style road crossing)
--
-- Runs once per frame (~60 fps). The Lua state persists between frames,
-- so all game state lives in globals (lanes, pr, pc, score, ...).
--
-- Get from the bottom of the grid to the top without being hit.
-- Each crossing scores a point and shuffles the traffic faster.
--
-- Controls:
--   W / A / S / D   step up / left / down / right (one cell per press)
--   or click a cell to step toward it from where you stand
--   click the bar / any key to start and restart
--
-- Layout (7x7):
--   row 0       goal strip (SlatePurple)
--   rows 1-5    five lanes of traffic: Terracotta cars drive right,
--               DustyRose cars drive left, both wrapping around
--   row 6       safe start strip (Navy)

t = (t or 0) + 1
best = best or 0

local SIZE = 7 -- display size
local GOAL_ROW = 0
local START_ROW = 6
local START_COL = 3
local KEYS = { "w", "a", "s", "d" }
local KEY_DIRS = { w = { -1, 0 }, a = { 0, -1 }, s = { 1, 0 }, d = { 0, 1 } }
local RIGHT_COLOR = "Terracotta"
local LEFT_COLOR = "DustyRose"

-- Intro scroller: a tiny 3x5 pixel font for the word CROSS.
local FONT = {
	C = { "011", "100", "100", "100", "011" },
	R = { "110", "101", "110", "101", "101" },
	O = { "111", "101", "101", "101", "111" },
	S = { "011", "100", "010", "001", "110" },
}
local TITLE = "CROSS"
local TITLE_COLORS = { "Orange", "Terracotta", "DustyRose", "Peach", "Cream" }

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

local function clamp(v, lo, hi)
	return math.max(lo, math.min(hi, v))
end

-- Traffic -----------------------------------------------------------------

-- A lane's cars are a ring pattern of SIZE slots that slides sideways.
-- Cars are never adjacent on the ring, so every lane always has gaps.
local function make_pattern(count)
	local pattern, placed
	repeat
		pattern = {}
		for i = 1, SIZE do
			pattern[i] = false
		end
		placed = 0
		local tries = 0
		while placed < count and tries < 60 do
			tries = tries + 1
			local i = math.random(1, SIZE)
			local prev = (i - 2) % SIZE + 1
			local nxt = i % SIZE + 1
			if not pattern[i] and not pattern[prev] and not pattern[nxt] then
				pattern[i] = true
				placed = placed + 1
			end
		end
	until placed == count
	return pattern
end

local function build_lanes()
	lanes = {}
	local count = math.min(2 + math.floor(level / 3), 3)
	for row = 1, SIZE - 2 do
		lanes[row] = {
			dir = (row % 2 == 0) and 1 or -1,
			interval = math.max(8, math.random(18, 34) - level * 2),
			clock = math.random(0, 5),
			offset = math.random(0, SIZE - 1),
			pattern = make_pattern(count),
		}
	end
end

-- Is there a car on this display cell?
local function car_at(row, col)
	local lane = lanes[row]
	if not lane then
		return false
	end
	return lane.pattern[(col - lane.offset) % SIZE + 1]
end

-- Game flow ---------------------------------------------------------------

local function reset_player()
	pr, pc = START_ROW, START_COL
end

local function new_game()
	score = 0
	lives = 3
	level = 1
	msg = ""
	msg_timer = 0
	dead_timer = 0
	over_wait = 0
	build_lanes()
	reset_player()
	phase = "play"
end

local function hit()
	lives = lives - 1
	best = math.max(best, score)
	dead_timer = 45
	if lives <= 0 then
		phase = "over"
		over_wait = 30
	else
		phase = "dead"
	end
end

if not phase then
	new_game()
	phase = "title"
end

-- Input -------------------------------------------------------------------

-- Keys and clicks must always be consumed, whatever the phase.
local dir = nil
local any_key = false
for _, k in ipairs(KEYS) do
	if interact.take_key(k) then
		any_key = true
		if not dir then
			dir = KEY_DIRS[k]
		end
	end
end

local clicked_any = false
for row = 0, SIZE - 1 do
	for col = 0, SIZE - 1 do
		if interact.take_cell(row, col) then
			clicked_any = true
			if not dir then
				-- Step toward the clicked cell; vertical wins ties.
				local dr, dc = row - pr, col - pc
				if math.abs(dr) >= math.abs(dc) then
					if dr ~= 0 then
						dir = { dr < 0 and -1 or 1, 0 }
					end
				else
					dir = { 0, dc < 0 and -1 or 1 }
				end
			end
		end
	end
end
local bar = interact.take_text()

if phase == "title" then
	if any_key or clicked_any or bar then
		new_game()
	end
elseif phase == "over" then
	if over_wait > 0 then
		over_wait = over_wait - 1 -- brief pause so a last keypress can't skip the result
	elseif any_key or clicked_any or bar then
		new_game()
	end
elseif phase == "dead" then
	dead_timer = dead_timer - 1
	if dead_timer <= 0 then
		reset_player()
		phase = "play"
	end
else -- "play"
	-- Move the player.
	if dir then
		pr = clamp(pr + dir[1], 0, SIZE - 1)
		pc = clamp(pc + dir[2], 0, SIZE - 1)
		if pr == GOAL_ROW then
			score = score + 1
			level = level + 1
			best = math.max(best, score)
			build_lanes()
			reset_player()
			msg = "Crossed! Level " .. level
			msg_timer = 60
		end
	end

	-- Move the traffic.
	for row = 1, SIZE - 2 do
		local lane = lanes[row]
		lane.clock = lane.clock + 1
		if lane.clock >= lane.interval then
			lane.clock = 0
			lane.offset = (lane.offset + lane.dir) % SIZE
		end
	end

	-- Hit by a car (whether you stepped into it or it drove into you).
	if car_at(pr, pc) then
		hit()
	end
end

-- Rendering ---------------------------------------------------------------

if phase == "title" then
	-- Attract mode: "CROSS" scrolling right to left, one column per 5 frames.
	local offset = math.floor(t / 5) % #strip
	for col = 0, SIZE - 1 do
		local column = strip[(offset + col) % #strip + 1]
		for row = 0, SIZE - 1 do
			display.set_cell(row, col, column[row] or "Midnight")
		end
	end
	display.set_text("CROSS - WASD to start", "Midnight")
else
	display.clear()

	if msg_timer > 0 then
		msg_timer = msg_timer - 1
	end

	-- Goal and start strips.
	for col = 0, SIZE - 1 do
		display.set_cell(GOAL_ROW, col, "SlatePurple")
		display.set_cell(START_ROW, col, "Navy")
	end

	-- Cars: color shows which way each lane drives.
	for row = 1, SIZE - 2 do
		local lane = lanes[row]
		local color = (lane.dir > 0) and RIGHT_COLOR or LEFT_COLOR
		for col = 0, SIZE - 1 do
			if car_at(row, col) then
				display.set_cell(row, col, color)
			end
		end
	end

	-- Player (blinks Orange after a hit).
	local player_color = "Cream"
	if phase == "dead" or phase == "over" then
		player_color = (math.floor(t / 5) % 2 == 0) and "Cream" or "Orange"
	end
	display.set_cell(pr, pc, player_color)

	-- Bar reflects the game state.
	if phase == "over" then
		display.set_text("Game over! Crossed " .. score .. ", best " .. best .. " - click to restart", "DustyRose")
	elseif phase == "dead" then
		display.set_text("Splat! " .. lives .. (lives == 1 and " life left" or " lives left"), "Terracotta")
	elseif msg_timer > 0 then
		display.set_text(msg, "Terracotta")
	else
		display.set_text("Lv " .. level .. "  Lives " .. lives .. "  Crossed " .. score, "Navy")
	end
end
