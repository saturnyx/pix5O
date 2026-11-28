-- script.lua — FLIP demo (Lights Out puzzle)
--
-- Runs once per frame (~60 fps). The Lua state persists between frames,
-- so all game state lives in globals (board, level, moves, ...).
--
-- Turn every light off. Clicking a cell flips it AND its four neighbors.
-- Puzzles are built by scrambling a solved board, so each one is solvable
-- in at most "par" clicks.
--
-- Controls (mouse only):
--   click a cell    flip it and its neighbors
--   click the bar   reset the current puzzle
--   after a win     click anywhere to go to the next level
--
-- Layout: a 5x5 board centered on the 7x7 grid, with a dark ring around it.

t = (t or 0) + 1

local SIZE = 7 -- display size
local N = 5 -- board size
local OFFSET = 1 -- board's top-left cell on the display
local ON_COLOR = "Peach"
local OFF_COLOR = "Navy"
local WAVE = { "Navy", "SlatePurple", "DustyRose", "Terracotta", "Orange", "Peach", "Cream" }

-- Intro scroller: a tiny 3x5 pixel font for the word FLIP.
local FONT = {
	F = { "111", "100", "110", "100", "100" },
	L = { "100", "100", "100", "100", "111" },
	I = { "111", "010", "010", "010", "111" },
	P = { "110", "101", "110", "100", "100" },
}
local TITLE = "FLIP"
local TITLE_COLORS = { "Orange", "Terracotta", "DustyRose", "Peach" }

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

-- Board helpers ----------------------------------------------------------

local NEIGHBORS = { { 0, 0 }, { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local function empty_board()
	local b = {}
	for r = 0, N - 1 do
		b[r] = {}
		for c = 0, N - 1 do
			b[r][c] = false
		end
	end
	return b
end

local function copy_board(src)
	local b = {}
	for r = 0, N - 1 do
		b[r] = {}
		for c = 0, N - 1 do
			b[r][c] = src[r][c]
		end
	end
	return b
end

local function is_solved(b)
	for r = 0, N - 1 do
		for c = 0, N - 1 do
			if b[r][c] then
				return false
			end
		end
	end
	return true
end

-- Flip a cell and its neighbors (ignoring anything off the board).
local function press(b, r, c)
	for _, d in ipairs(NEIGHBORS) do
		local rr, cc = r + d[1], c + d[2]
		if rr >= 0 and rr < N and cc >= 0 and cc < N then
			b[rr][cc] = not b[rr][cc]
		end
	end
end

-- Game flow ---------------------------------------------------------------

local function new_level(n)
	level = n
	local presses = math.min(2 + n, 12)

	-- Scramble a solved board with `presses` distinct clicks. Retry in the
	-- rare case the clicks cancel out and leave it solved.
	local b
	repeat
		b = empty_board()
		local cells = {}
		for i = 0, N * N - 1 do
			cells[#cells + 1] = i
		end
		for i = #cells, 2, -1 do
			local j = math.random(1, i)
			cells[i], cells[j] = cells[j], cells[i]
		end
		for i = 1, presses do
			local idx = cells[i]
			press(b, math.floor(idx / N), idx % N)
		end
	until not is_solved(b)

	start_board = copy_board(b)
	board = b
	par = presses
	moves = 0
	flash_timer = 0
	flash_r, flash_c = 0, 0
	won_wait = 0
	phase = "play"
end

if not phase then
	new_level(1)
	phase = "title"
	solved_count = 0
end

-- Input -------------------------------------------------------------------

-- Keys aren't used, but consume them anyway so they never pile up.
local any_key = false
for _, k in ipairs({ "w", "a", "s", "d" }) do
	if interact.take_key(k) then
		any_key = true
	end
end

-- Cell clicks must always be consumed; remember the first board cell hit.
local clicked_any = false
local hit_r, hit_c = nil, nil
for row = 0, SIZE - 1 do
	for col = 0, SIZE - 1 do
		if interact.take_cell(row, col) then
			clicked_any = true
			local r, c = row - OFFSET, col - OFFSET
			if r >= 0 and r < N and c >= 0 and c < N and not hit_r then
				hit_r, hit_c = r, c
			end
		end
	end
end
local bar = interact.take_text()

if phase == "title" then
	if clicked_any or bar or any_key then
		new_level(1)
	end
elseif phase == "won" then
	if won_wait > 0 then
		won_wait = won_wait - 1 -- brief pause so a stray click can't skip the cheer
	elseif clicked_any or bar then
		new_level(level + 1)
	end
else -- "play"
	if bar then
		board = copy_board(start_board)
		moves = 0
		flash_timer = 0
	elseif hit_r then
		press(board, hit_r, hit_c)
		moves = moves + 1
		flash_r, flash_c = hit_r, hit_c
		flash_timer = 8
		if is_solved(board) then
			solved_count = solved_count + 1
			phase = "won"
			won_wait = 30
		end
	end
end

-- Rendering ---------------------------------------------------------------

if phase == "title" then
	-- Attract mode: "FLIP" scrolling right to left, one column per 5 frames.
	local offset = math.floor(t / 5) % #strip
	for col = 0, SIZE - 1 do
		local column = strip[(offset + col) % #strip + 1]
		for row = 0, SIZE - 1 do
			display.set_cell(row, col, column[row] or "Midnight")
		end
	end
	display.set_text("FLIP - click to start", "Midnight")
elseif phase == "won" then
	-- Celebration: a color wave sweeping the diagonals.
	for row = 0, SIZE - 1 do
		for col = 0, SIZE - 1 do
			local i = (row + col + math.floor(t / 3)) % #WAVE
			display.set_cell(row, col, WAVE[i + 1])
		end
	end
	if moves <= par then
		display.set_text("Perfect! Level " .. level .. " in " .. moves .. " - click for next", "Terracotta")
	else
		display.set_text("Solved in " .. moves .. " (par " .. par .. ") - click for next", "Terracotta")
	end
else
	display.clear()

	if flash_timer > 0 then
		flash_timer = flash_timer - 1
	end

	for r = 0, N - 1 do
		for c = 0, N - 1 do
			local color = board[r][c] and ON_COLOR or OFF_COLOR
			-- The cell you just clicked glows Cream for a moment.
			if flash_timer > 0 and r == flash_r and c == flash_c then
				color = "Cream"
			end
			display.set_cell(r + OFFSET, c + OFFSET, color)
		end
	end

	display.set_text("Lv " .. level .. "  Moves " .. moves .. "  Par " .. par, "Navy")
end
