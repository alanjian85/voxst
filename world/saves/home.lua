-- name: Hillside cabin
local MIN_X, MAX_X = -18, 18
local MIN_Z, MAX_Z = -18, 18

local DIRT  = 1
local GLASS = 2
local LOG   = 3
local PLANK = 4

local FLOOR_MAT  = PLANK
local WALL_MAT   = PLANK
local TRIM_MAT   = LOG
local WINDOW_MAT = nil

local function height_at(x, z)
    local h = math.sin(x * 0.22) * 1.4 + math.cos(z * 0.20) * 1.4
    return math.floor(h + 0.5)
end

for z = MIN_Z, MAX_Z do
    for x = MIN_X, MAX_X do
        set(x, height_at(x, z), z, GLASS)
    end
end

local trees = { { -11, -9 }, { 12, -8 }, { 9, 12 } }
for _, t in ipairs(trees) do
    local tx, tz = t[1], t[2]
    local gy = height_at(tx, tz)
    for y = gy + 1, gy + 3 do
        set(tx, y, tz, LOG)
    end
    local ly = gy + 4
    set(tx, ly, tz, PLANK)
    set(tx + 1, ly, tz, PLANK)
    set(tx - 1, ly, tz, PLANK)
    set(tx, ly, tz + 1, PLANK)
    set(tx, ly, tz - 1, PLANK)
    set(tx, ly + 1, tz, PLANK)
end

local hx, hz = 0, 0
local base_y = height_at(hx, hz)
for dx = -3, 3 do
    for dz = -3, 3 do
        local h = height_at(hx + dx, hz + dz)
        if h > base_y then base_y = h end
    end
end

local floor_y = base_y + 1
local wall_h = 3

for dx = -3, 3 do
    for dz = -3, 3 do
        local x = hx + dx
        local z = hz + dz
        local under_y = height_at(x, z)
        for y = under_y, floor_y - 1 do
            set(x, y, z, DIRT)
        end
        set(x, floor_y, z, FLOOR_MAT)
    end
end

for dy = 1, wall_h do
    local y = floor_y + dy
    for d = -3, 3 do
        local is_corner = (math.abs(d) == 3)

        local nz_mat = is_corner and TRIM_MAT or WALL_MAT
        if dy == 2 and (d == -2 or d == 2) then
            if WINDOW_MAT then set(hx + d, y, hz - 3, WINDOW_MAT) end
        else
            set(hx + d, y, hz - 3, nz_mat)
        end

        if not (d == 0 and dy <= 2) then
            local sz_mat = is_corner and TRIM_MAT or WALL_MAT
            if dy == 2 and (d == -2 or d == 2) then
                if WINDOW_MAT then set(hx + d, y, hz + 3, WINDOW_MAT) end
            else
                set(hx + d, y, hz + 3, sz_mat)
            end
        end

        local wx_mat = is_corner and TRIM_MAT or WALL_MAT
        if dy == 2 and (d == -1 or d == 1) then
            if WINDOW_MAT then set(hx - 3, y, hz + d, WINDOW_MAT) end
        else
            set(hx - 3, y, hz + d, wx_mat)
        end

        local ex_mat = is_corner and TRIM_MAT or WALL_MAT
        if dy == 2 and (d == -1 or d == 1) then
            if WINDOW_MAT then set(hx + 3, y, hz + d, WINDOW_MAT) end
        else
            set(hx + 3, y, hz + d, ex_mat)
        end
    end
end

local ceiling_y = floor_y + wall_h + 1
for dx = -3, 3 do
    for dz = -3, 3 do
        set(hx + dx, ceiling_y, hz + dz, TRIM_MAT)
    end
end

for d = -4, 4 do
    set(hx + d, ceiling_y, hz - 4, TRIM_MAT)
    set(hx + d, ceiling_y, hz + 4, TRIM_MAT)
    set(hx - 4, ceiling_y, hz + d, TRIM_MAT)
    set(hx + 4, ceiling_y, hz + d, TRIM_MAT)
end

for step = 0, 2 do
    local r = 3 - step
    local y = ceiling_y + step
    for z = hz - 3, hz + 3 do
        set(hx - r, y, z, TRIM_MAT)
        set(hx + r, y, z, TRIM_MAT)
    end
    for x = -r, r do
        set(hx + x, y, hz - 3, TRIM_MAT)
        set(hx + x, y, hz + 3, TRIM_MAT)
    end
end
for z = hz - 3, hz + 3 do
    set(hx, ceiling_y + 3, z, TRIM_MAT)
end

local step_z = hz + 4
local step_ground = height_at(hx, step_z)
for y = step_ground, floor_y do
    set(hx, y, step_z, (y == floor_y) and FLOOR_MAT or DIRT)
end

set(0, 3, 4, 0)
set(0, 2, 4, 0)
set(0, 2, 4, 3)
set(-8, 0, 8, 1)
set(-8, 1, 8, 1)
set(-7, 0, 8, 1)
set(-7, 0, 9, 1)
set(-8, 0, 9, 1)
set(-8, 1, 9, 1)
set(-8, 0, 9, 0)
set(-8, 0, 8, 0)
set(-8, 1, 9, 0)
set(-8, 1, 8, 0)
set(-7, 0, 8, 0)
set(-7, 0, 9, 0)
set(0, 3, 4, 1)
set(-1, 3, 4, 1)
set(-1, 3, 5, 1)
set(-2, 3, 5, 1)
set(-1, 4, 4, 1)
set(-1, 4, 5, 1)
set(0, 4, 4, 1)
set(0, 4, 5, 1)
set(0, 5, 5, 1)
set(1, 5, 5, 1)
set(2, 5, 5, 1)
set(2, 1, 9, 1)
set(2, 1, 10, 1)
set(2, 2, 10, 1)
set(1, 2, 10, 1)
set(1, 1, 9, 1)
set(2, 2, 9, 1)
set(1, 2, 9, 1)
set(0, 2, 9, 1)
set(0, 2, 8, 1)
set(3, 3, 5, 1)
set(3, 3, 6, 1)
set(2, 3, 6, 1)
set(2, 3, 7, 1)
set(2, 4, 7, 1)
set(4, 2, 8, 3)
set(4, 2, 9, 3)
set(4, 2, 10, 3)
set(4, 3, 10, 3)
set(4, 4, 10, 3)
set(4, 5, 10, 3)
set(4, 5, 10, 0)
set(4, 4, 10, 0)
set(4, 3, 10, 0)
set(4, 2, 10, 0)
set(4, 2, 9, 0)
set(4, 1, 9, 0)
set(4, 2, 8, 0)
set(3, 1, 12, 1)
set(3, 1, 13, 1)
set(2, 1, 12, 1)
set(2, 2, 12, 1)
set(1, 2, 12, 1)
set(6, 3, 5, 1)
set(6, 3, 6, 1)
set(5, 3, 6, 1)
set(7, 3, 6, 1)
set(8, 3, 6, 1)
set(8, 3, 7, 1)
set(7, 3, 7, 1)
set(-10, 3, -10, 1)
set(-10, 4, -10, 1)
set(-10, 4, -11, 1)
set(-9, 4, -11, 1)
set(-8, 4, -11, 1)
set(-7, 4, -11, 1)
set(-7, 4, -12, 1)
set(-9, 4, -12, 1)
set(-9, 5, -12, 1)
set(-9, 4, -13, 1)
set(-8, 4, -12, 1)
set(0, 5, 5, 0)
set(0, 4, 5, 0)
set(0, 4, 4, 0)
set(0, 3, 4, 0)
set(-1, 4, 5, 0)
set(-1, 4, 4, 0)
set(-1, 3, 5, 0)
set(-1, 3, 4, 0)
set(1, 2, 4, 1)
set(1, 3, 4, 1)
set(1, 4, 4, 1)
set(1, 4, 4, 0)
set(1, 3, 4, 0)
set(0, 2, 4, 0)
set(1, 2, 4, 0)
set(1, 2, 5, 1)
set(1, 3, 5, 1)
set(2, 3, 4, 1)
set(1, 4, 5, 1)
set(0, 4, 5, 1)
set(4, 1, 9, 1)
set(4, 2, 9, 1)
set(4, 1, 10, 1)
set(4, 1, 11, 1)
set(0, 5, -3, 0)
set(0, 4, -3, 0)
set(2, 5, 5, 0)
set(0, 0, 13, 1)
set(0, 1, 13, 1)
set(-1, 1, 8, 1)
set(-2, 1, 7, 1)
set(-3, 1, 6, 1)
set(-2, 2, 7, 1)
set(-3, 2, 7, 1)
set(-3, 2, 6, 1)
set(-3, 3, 6, 1)
set(-4, 3, 6, 1)
set(-4, 4, 6, 1)
set(1, 3, 5, 0)
set(0, 4, 5, 0)
set(1, 4, 5, 0)
set(1, 5, 5, 0)
set(3, 3, 6, 0)
set(2, 3, 7, 0)
