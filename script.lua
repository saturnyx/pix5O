-- script.lua — PIX5O demo
--
-- Runs once per frame (~60 fps). The Lua state persists between frames,
-- so all state lives in globals (cursor, painted, ...).
--
-- display — writes to what you see:
--   display.set_cell(row, col, color)  0-based indices
--   display.get_cell(row, col)         -> color name
--   display.fill(color)                fill the whole 7x7 grid
--   display.clear()                    fill with "Midnight"
--   display.set_text(text, color)      set the bar text; color paints
--                                      the bar's background (text stays
--                                      cream)
--   display.get_text()                 -> text, color name
--   colors: "Midnight", "Navy", "SlatePurple", "DustyRose", "Terracotta",
--           "Orange", "Peach", "Cream" (case-insensitive)
--
-- interact — reads-and-resets latched input (each flag returns true once):
--   interact.take_cell(row, col) -> bool   was that cell clicked?
--   interact.take_text()         -> bool   was the text bar clicked?
--   interact.take_key(key)       -> bool?  key: "w", "a", "s", "d";
--                                          nil for unknown keys
--
-- The demo: move the blinking cursor with WASD, click cells to cycle
-- their color (click a Cream cell to erase it), click the bar to cycle
-- its background.

t = (t or 0) + 1

local PALETTE = { "Navy", "SlatePurple", "DustyRose", "Terracotta", "Orange", "Peach", "Cream" }
-- Absolute screen directions in (row, col) steps: W=up, A=left,
-- S=down, D=right.
local DIRECTIONS = { w = { -1, 0 }, a = { 0, -1 }, s = { 1, 0 }, d = { 0, 1 } }
-- Colors of the shimmer wave shown on unpainted cells.
local SHIMMER = { "Midnight", "Midnight", "Navy", "SlatePurple" }

if not cursor then
	cursor = { 3, 3 }
	painted = {} -- ["row,col"] -> index into PALETTE (nil = unpainted)
	bar_color = 0 -- 0 = Midnight, otherwise an index into PALETTE
end

-- Input ------------------------------------------------------------------

for key, d in pairs(DIRECTIONS) do
	if interact.take_key(key) then
		-- Move the cursor, wrapping at the grid edges.
		cursor[1] = (cursor[1] + d[1]) % 7
		cursor[2] = (cursor[2] + d[2]) % 7
	end
end

-- Clicking a cell advances its color through the palette; clicking the
-- last color erases it back to the shimmer.
for row = 0, 6 do
	for col = 0, 6 do
		if interact.take_cell(row, col) then
			local k = row .. "," .. col
			local idx = painted[k]
			if not idx then
				painted[k] = 1
			elseif idx >= #PALETTE then
				painted[k] = nil
			else
				painted[k] = idx + 1
			end
		end
	end
end

-- Clicking the bar cycles its background through the palette.
if interact.take_text() then
	bar_color = (bar_color + 1) % (#PALETTE + 1)
end

-- Rendering --------------------------------------------------------------

display.clear()

for row = 0, 6 do
	for col = 0, 6 do
		local k = row .. "," .. col
		if painted[k] then
			display.set_cell(row, col, PALETTE[painted[k]])
		else
			-- Slow diagonal shimmer on untouched cells.
			local i = (row + col + math.floor(t / 6)) % #SHIMMER
			display.set_cell(row, col, SHIMMER[i + 1])
		end
	end
end

-- The cursor blinks so it stays visible over any cell color.
local cursor_color = math.floor(t / 15) % 2 == 0 and "Cream" or "Orange"
display.set_cell(cursor[1], cursor[2], cursor_color)

local bar_bg = bar_color == 0 and "Midnight" or PALETTE[bar_color]
display.set_text(string.format("PIX5O                      Press E to select game script"), bar_bg)
