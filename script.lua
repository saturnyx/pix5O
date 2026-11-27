-- script.lua
-- Runs once per frame. The Lua state persists between frames, so values
-- stored in globals (like `message` and `flash` below) survive frames.
--
-- display — writes to what you see:
--   display.set_cell(row, col, color)  0-based indices
--   display.get_cell(row, col)         -> color name
--   display.fill(color)                fill the whole 7x7 grid
--   display.clear()                    fill with "Midnight"
--   display.set_text(text, color)      set the bar text; color paints
--                                      the bar's background (text stays cream)
--   display.get_text()                 -> text, color name
--   colors: "Midnight", "Navy", "SlatePurple", "DustyRose", "Terracotta", "Orange", "Peach", "Cream" (case-insensitive)
--
-- interact — reads-and-resets latched input (each flag returns true once):
--   interact.take_cell(row, col) -> bool   was that cell clicked?
--   interact.take_text()         -> bool   was the text bar clicked?
--   interact.take_key(key)       -> bool?  key: "w", "a", "s", "d";
--                                          nil for unknown keys

local DEFAULT_MESSAGE = "Click cells or press WASD (W/A/S fill, D clears)"

-- Fill the grid with the key's color; D clears.
if interact.take_key("w") then
	display.fill("Orange")
elseif interact.take_key("a") then
	display.fill("Navy")
elseif interact.take_key("s") then
	display.fill("DustyRose")
elseif interact.take_key("d") then
	display.clear()
end

-- Clicking a cell tints it green.
for row = 0, 6 do
	for col = 0, 6 do
		if interact.take_cell(row, col) then
			display.set_cell(row, col, "Peach")
		end
	end
end

-- Clicking the bar flashes a message for ~1.5 seconds (90 frames).
flash = flash or 0
if interact.take_text() then
	flash = 90
	message = "You clicked the text bar!"
end
if flash > 0 then
	flash = flash - 1
else
	message = DEFAULT_MESSAGE
end
display.set_text(message or DEFAULT_MESSAGE, "Navy")
