---@meta

---@class Display
display = {}

---@param row integer 0-indexed row
---@param col integer 0-indexed column
---@param color string
function display.set_cell(row, col, color) end

---@param row integer
---@param col integer
---@return string
function display.get_cell(row, col) end

---@param color string
function display.fill(color) end

function display.clear() end

---@param text string
---@param color string
function display.set_text(text, color) end

---@return string text, string color
function display.get_text() end


---@class Interact
interact = {}

---@param row integer
---@param col integer
---@return boolean
function interact.take_cell(row, col) end

---@return boolean
function interact.take_text() end

---@param key string
---@return boolean
function interact.take_key(key) end
