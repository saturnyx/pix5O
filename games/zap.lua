-- script.lua — ZAP demo (Space Invaders-style shooter)
--
-- Runs once per frame (~60 fps). The Lua state persists between frames,
-- so all game state lives in globals (aliens, bullet, bombs, score, ...).
--
-- Shoot the marching aliens before they reach the bottom, and dodge
-- their bombs. Clear a wave to face a bigger, faster one.
--
-- Controls:
--   A / D        move left / right
--   W or S       fire (one bullet on screen at a time)
--   click a cell move to that column and fire
--   click the bar pause / resume (and start / restart)
--
-- Layout (7x7): aliens march across the top, you live on the bottom row.
--   Cream = you, Peach = your bullet, SlatePurple = alien bombs,
--   DustyRose / Terracotta / Orange = alien rows.

t = (t or 0) + 1
best = best or 0

local SIZE = 7
local PLAYER_ROW = SIZE - 1
local ROW_COLORS = { [0] = "DustyRose", [1] = "Terracotta", [2] = "Orange" }

-- Intro scroller: a tiny 3x5 pixel font for the word ZAP.
local FONT = {
	Z = { "111", "001", "010", "100", "111" },
	A = { "010", "101", "111", "101", "101" },
	P = { "110", "101", "110", "100", "100" },
}
local TITLE = "ZAP"
local TITLE_COLORS = { "Orange", "Terracotta", "DustyRose" }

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

-- Aliens ------------------------------------------------------------------
-- The formation is a small grid (aliens[r][c]) whose top-left corner sits at
-- display cell (ay, ax). Alien (r, c) is drawn at (ay + r, ax + c).

local function build_wave()
	rows = (level >= 2) and 3 or 2
	cols = (level >= 3) and 4 or 3
	aliens = {}
	for r = 0, rows - 1 do
		aliens[r] = {}
		for c = 0, cols - 1 do
			aliens[r][c] = true
		end
	end
	alive = rows * cols
	ax = math.floor((SIZE - cols) / 2)
	ay = math.min(math.floor((level - 1) / 3), 1)
	dirx = 1
	alien_clock = 0
	bullet = nil
	bullet_clock = 0
	bombs = {}
	bomb_clock = 0
	bomb_spawn_clock = 0
	bomb_interval = 80
end

-- Fewer aliens and higher levels mean a faster march.
local function alien_interval()
	return math.max(5, 4 + alive * 2 - level)
end

-- Leftmost / rightmost living column and lowest living row of the formation.
local function extents()
	local minc, maxc, maxr = 99, -1, -1
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			if aliens[r][c] then
				minc = math.min(minc, c)
				maxc = math.max(maxc, c)
				maxr = math.max(maxr, r)
			end
		end
	end
	return minc, maxc, maxr
end

-- Game flow ---------------------------------------------------------------

local function new_game()
	score = 0
	lives = 3
	level = 1
	pc = 3
	paused = false
	pause_timer = 0
	over_wait = 0
	build_wave()
	phase = "play"
end

local function next_wave()
	level = level + 1
	build_wave()
	phase = "wave"
	pause_timer = 70
end

local function hit_player()
	lives = lives - 1
	bombs = {}
	bullet = nil
	if lives <= 0 then
		best = math.max(best, score)
		phase = "over"
		over_wait = 30
	else
		phase = "dead"
		pause_timer = 60
	end
end

-- Did the bullet just land on a living alien?
local function bullet_hits()
	if not bullet then
		return
	end
	local fr, fc = bullet[1] - ay, bullet[2] - ax
	if fr >= 0 and fr < rows and fc >= 0 and fc < cols and aliens[fr][fc] then
		aliens[fr][fc] = false
		alive = alive - 1
		score = score + 1
		bullet = nil
		best = math.max(best, score)
		if alive == 0 then
			next_wave()
		end
	end
end

-- March one step: sideways, or down one row (and reverse) at an edge.
local function alien_step()
	local minc, maxc = extents()
	if ax + minc + dirx < 0 or ax + maxc + dirx > SIZE - 1 then
		ay = ay + 1
		dirx = -dirx
	else
		ax = ax + dirx
	end
	local _, _, maxr = extents()
	if ay + maxr >= PLAYER_ROW then
		best = math.max(best, score)
		phase = "over"
		over_wait = 30
	end
end

-- A random column's lowest living alien drops a bomb.
local function spawn_bomb()
	if #bombs >= 2 then
		return
	end
	local living = {}
	for c = 0, cols - 1 do
		for r = rows - 1, 0, -1 do
			if aliens[r][c] then
				living[#living + 1] = { r, c }
				break
			end
		end
	end
	if #living == 0 then
		return
	end
	local p = living[math.random(1, #living)]
	local br, bc = ay + p[1] + 1, ax + p[2]
	if br <= PLAYER_ROW then
		bombs[#bombs + 1] = { br, bc }
	end
end

if not phase then
	new_game()
	phase = "title"
end

-- Input -------------------------------------------------------------------

-- Keys and clicks must always be consumed, whatever the phase.
local key_a = interact.take_key("a")
local key_d = interact.take_key("d")
local key_w = interact.take_key("w")
local key_s = interact.take_key("s")
local any_key = key_a or key_d or key_w or key_s

local clicked_any = false
local click_col = nil
for row = 0, SIZE - 1 do
	for col = 0, SIZE - 1 do
		if interact.take_cell(row, col) then
			clicked_any = true
			if not click_col then
				click_col = col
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
	-- Clicks restart (not keys, so mashing fire can't skip the result).
	if over_wait > 0 then
		over_wait = over_wait - 1
	elseif clicked_any or bar then
		new_game()
	end
elseif phase == "dead" or phase == "wave" then
	pause_timer = pause_timer - 1
	if pause_timer <= 0 then
		phase = "play"
	end
else -- "play"
	if bar then
		paused = not paused
	end

	if not paused then
		if key_a then
			pc = math.max(0, pc - 1)
		end
		if key_d then
			pc = math.min(SIZE - 1, pc + 1)
		end
		local fire = key_w or key_s
		if click_col then
			pc = click_col
			fire = true
		end
		if fire and not bullet then
			bullet = { PLAYER_ROW - 1, pc }
			bullet_clock = 0
			bullet_hits()
		end
	end
end

-- Simulation --------------------------------------------------------------

if phase == "play" and not paused then
	-- Your bullet climbs one cell every 3 frames.
	if bullet then
		bullet_clock = bullet_clock + 1
		if bullet_clock >= 3 then
			bullet_clock = 0
			bullet[1] = bullet[1] - 1
			if bullet[1] < 0 then
				bullet = nil
			else
				bullet_hits()
			end
		end
	end

	-- The formation marches.
	if phase == "play" then
		alien_clock = alien_clock + 1
		if alien_clock >= alien_interval() then
			alien_clock = 0
			alien_step()
			if phase == "play" then
				bullet_hits()
			end
		end
	end

	-- Bombs drop now and then, and fall one cell at a time.
	if phase == "play" then
		bomb_spawn_clock = bomb_spawn_clock + 1
		if bomb_spawn_clock >= bomb_interval then
			bomb_spawn_clock = 0
			bomb_interval = math.max(35, math.random(60, 110) - level * 8)
			spawn_bomb()
		end

		bomb_clock = bomb_clock + 1
		if bomb_clock >= math.max(5, 9 - math.floor(level / 2)) then
			bomb_clock = 0
			for i = #bombs, 1, -1 do
				bombs[i][1] = bombs[i][1] + 1
				if bombs[i][1] > PLAYER_ROW then
					table.remove(bombs, i)
				end
			end
		end

		-- A bullet and a bomb in the same cell cancel each other out.
		if bullet then
			for i = #bombs, 1, -1 do
				if bombs[i][1] == bullet[1] and bombs[i][2] == bullet[2] then
					table.remove(bombs, i)
					bullet = nil
					break
				end
			end
		end
	end

	-- A bomb on your cell hits you (whether it fell or you stepped in).
	if phase == "play" then
		for _, b in ipairs(bombs) do
			if b[1] == PLAYER_ROW and b[2] == pc then
				hit_player()
				break
			end
		end
	end
end

-- Rendering ---------------------------------------------------------------

if phase == "title" then
	-- Attract mode: "ZAP" scrolling right to left, one column per 5 frames.
	local offset = math.floor(t / 5) % #strip
	for col = 0, SIZE - 1 do
		local column = strip[(offset + col) % #strip + 1]
		for row = 0, SIZE - 1 do
			display.set_cell(row, col, column[row] or "Midnight")
		end
	end
	display.set_text("ZAP - A/D to start", "Midnight")
else
	display.clear()

	-- Aliens.
	for r = 0, rows - 1 do
		for c = 0, cols - 1 do
			local row, col = ay + r, ax + c
			if aliens[r][c] and row >= 0 and row < SIZE and col >= 0 and col < SIZE then
				display.set_cell(row, col, ROW_COLORS[r])
			end
		end
	end

	-- Bombs and your bullet.
	for _, b in ipairs(bombs) do
		if b[1] >= 0 and b[1] < SIZE then
			display.set_cell(b[1], b[2], "SlatePurple")
		end
	end
	if bullet then
		display.set_cell(bullet[1], bullet[2], "Peach")
	end

	-- You (blinks Orange after a hit).
	local player_color = "Cream"
	if phase == "dead" or phase == "over" then
		player_color = (math.floor(t / 5) % 2 == 0) and "Cream" or "Orange"
	end
	display.set_cell(PLAYER_ROW, pc, player_color)

	-- Bar reflects the game state.
	if phase == "over" then
		display.set_text("Game over! Score " .. score .. ", best " .. best .. " - click to restart", "DustyRose")
	elseif paused then
		display.set_text("Paused - click to resume", "Navy")
	elseif phase == "dead" then
		display.set_text("Hit! " .. lives .. (lives == 1 and " life left" or " lives left"), "Terracotta")
	elseif phase == "wave" then
		display.set_text("Wave " .. level .. "!", "Terracotta")
	else
		display.set_text("Score " .. score .. "  Lives " .. lives .. "  Wave " .. level, "Navy")
	end
end
