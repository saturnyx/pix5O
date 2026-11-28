
-- ==========================================
-- 128
-- 7x7 Grid Puzzle Game inspired by 2048
-- ==========================================

SIZE = 7
WIN_TARGET = 128

-- Colours
BG = "Midnight"
EMPTY_COLOR = "Midnight"

-- Tile brightness progression
TILE_COLORS = {
    "Navy",        -- 2
    "SlatePurple", -- 4
    "DustyRose",   -- 8
    "Terracotta",  -- 16
    "Orange",      -- 32
    "Peach",       -- 64
    "Cream",       -- 128+
}

-- ==========================================
-- INITIALISATION
-- ==========================================

function reset_game()
    grid = {}

    for row = 1, SIZE do
        grid[row] = {}

        for col = 1, SIZE do
            grid[row][col] = 0
        end
    end

    score = 0
    game_over = false
    won = false

    spawn_tile()
    spawn_tile()
end

if title_screen == nil then
    title_screen = true
end

-- ==========================================
-- TILE MANAGEMENT
-- ==========================================

function spawn_tile()
    local empty = {}

    for row = 1, SIZE do
        for col = 1, SIZE do
            if grid[row][col] == 0 then
                table.insert(empty, {
                    row = row,
                    col = col
                })
            end
        end
    end

    if #empty == 0 then
        return
    end

    local position = empty[math.random(1, #empty)]

    if math.random(1, 10) == 1 then
        grid[position.row][position.col] = 4
    else
        grid[position.row][position.col] = 2
    end
end

function get_tile_color(value)
    if value == 0 then
        return EMPTY_COLOR
    end

    local level = 1
    local current = value

    while current > 2 do
        current = current / 2
        level = level + 1
    end

    level = math.min(level, #TILE_COLORS)

    return TILE_COLORS[level]
end

-- ==========================================
-- MOVEMENT
-- ==========================================

function process_line(coords)
    local values = {}

    -- Collect non-empty tiles
    for i = 1, #coords do
        local pos = coords[i]
        local value = grid[pos[1]][pos[2]]

        if value ~= 0 then
            table.insert(values, value)
        end
    end

    -- Merge matching tiles
    local merged = {}
    local i = 1

    while i <= #values do
        if i < #values and values[i] == values[i + 1] then
            local new_value = values[i] * 2

            table.insert(merged, new_value)
            score = score + new_value

            if new_value >= WIN_TARGET then
                won = true
            end

            i = i + 2
        else
            table.insert(merged, values[i])
            i = i + 1
        end
    end

    -- Fill remaining spaces
    while #merged < SIZE do
        table.insert(merged, 0)
    end

    -- Update grid
    local changed = false

    for j = 1, SIZE do
        local pos = coords[j]

        if grid[pos[1]][pos[2]] ~= merged[j] then
            changed = true
        end

        grid[pos[1]][pos[2]] = merged[j]
    end

    return changed
end

-- ==========================================
-- GRID MOVEMENT
-- ==========================================

function move(direction)
    if game_over or title_screen or won then
        return
    end

    local changed = false

    for i = 1, SIZE do
        local coords = {}

        for j = 1, SIZE do
            local row = i
            local col = j

            if direction == "left" then
                col = j

            elseif direction == "right" then
                col = SIZE - j + 1

            elseif direction == "up" then
                row = j
                col = i

            elseif direction == "down" then
                row = SIZE - j + 1
                col = i
            end

            table.insert(coords, {row, col})
        end

        if process_line(coords) then
            changed = true
        end
    end

    if changed then
        spawn_tile()
    end

    check_game_over()
end

-- ==========================================
-- GAME OVER
-- ==========================================

function check_game_over()
    for row = 1, SIZE do
        for col = 1, SIZE do
            if grid[row][col] == 0 then
                return
            end
        end
    end

    -- Horizontal merges
    for row = 1, SIZE do
        for col = 1, SIZE - 1 do
            if grid[row][col] == grid[row][col + 1] then
                return
            end
        end
    end

    -- Vertical merges
    for row = 1, SIZE - 1 do
        for col = 1, SIZE do
            if grid[row][col] == grid[row + 1][col] then
                return
            end
        end
    end

    game_over = true
end

-- ==========================================
-- RENDERING
-- ==========================================

function render_grid()
    display.clear()

    for row = 1, SIZE do
        for col = 1, SIZE do
            local value = grid[row][col]

            display.set_cell(
                row - 1,
                col - 1,
                get_tile_color(value)
            )
        end
    end

    if won then
        display.set_text(
            "YOU WIN! 128 | Score: " .. score,
            "DustyRose"
        )
    else
        display.set_text(
            "Score: " .. score,
            "DustyRose"
        )
    end
end

-- ==========================================
-- TITLE SCREEN
-- ==========================================

function render_title()
    display.clear()

    -- Decorative tiles
    display.set_cell(2, 2, "SlatePurple")
    display.set_cell(2, 3, "Navy")
    display.set_cell(3, 2, "DustyRose")
    display.set_cell(3, 3, "Cream")

    display.set_text(
        "128 | CLICK TO START",
        "DustyRose"
    )
end

-- ==========================================
-- INPUT
-- ==========================================

function handle_input()
    local clicked = interact.take_text()

    -- Title screen
    if title_screen then
        local cell_clicked = false

        for row = 0, SIZE - 1 do
            for col = 0, SIZE - 1 do
                if interact.take_cell(row, col) then
                    cell_clicked = true
                end
            end
        end

        if clicked or cell_clicked then
            title_screen = false
            reset_game()
        end

        return
    end

    -- Win screen
    if won then
        if clicked then
            title_screen = true
        end

        interact.take_key("w")
        interact.take_key("a")
        interact.take_key("s")
        interact.take_key("d")

        return
    end

    -- Game over screen
    if game_over then
        if clicked then
            title_screen = true
        end

        interact.take_key("w")
        interact.take_key("a")
        interact.take_key("s")
        interact.take_key("d")

        return
    end

    -- Movement controls
    if interact.take_key("w") then
        move("up")
    end

    if interact.take_key("s") then
        move("down")
    end

    if interact.take_key("a") then
        move("left")
    end

    if interact.take_key("d") then
        move("right")
    end
end

-- ==========================================
-- MAIN LOOP
-- ==========================================

function render()
    if title_screen then
        render_title()
        return
    end

    render_grid()

    if won then
        display.set_text(
            "YOU WIN! Click to restart",
            "DustyRose"
        )
    elseif game_over then
        display.set_text(
            "GAME OVER! Click to restart",
            "DustyRose"
        )
    end
end

handle_input()
render()
