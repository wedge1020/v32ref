--#title "Gamepads (chapter 8)"
--#version "1.0"

-- Reads all four gamepads every frame and shows what the hardware reports:
-- whether each pad is connected, the 11-bit button mask, the frames-held
-- counters of A and B, a press counter using the "== 1" edge test, and a
-- square you can move with the D-pad.  Pad 0 also drives a small menu with
-- auto-repeat.  No assets.

local PAD_W   = 160                 -- the screen is split into 4 panels
local MIN_X, MAX_X = 8, 128
local MIN_Y, MAX_Y = 110, 230

local sq_x, sq_y = {}, {}           -- one square per pad (index pad + 1)
local presses    = {}               -- how many times A went down
local ready      = {}               -- Start toggles this

local items  = {"START GAME", "OPTIONS", "HIGH SCORES", "QUIT"}
local cursor = 1

function init()
    ioports.gpu.bgcolor = 0xFF201020
    for p = 1, 4 do
        sq_x[p] = MIN_X + 52
        sq_y[p] = MIN_Y + 40
        presses[p] = 0
        ready[p] = false
    end
end

local function update_menu()
    -- pad 0 must be the selected gamepad here
    local d = ioports.inp.down          -- frames held (> 0) or since release (< 0)
    local u = ioports.inp.up
    -- act on the first frame, then repeat every 6 frames once held 20 frames
    if d == 1 or (d > 20 and (d - 20) % 6 == 0) then
        cursor = cursor + 1
        if cursor > #items then cursor = 1 end
    end
    if u == 1 or (u > 20 and (u - 20) % 6 == 0) then
        cursor = cursor - 1
        if cursor < 1 then cursor = #items end
    end
end

local function draw_bits(x0, y0, mask)
    -- bit 10 is Left ... bit 0 is R (the order of the button ids)
    for b = 0, 10 do
        local on = (mask >> (10 - b)) & 1
        local x = x0 + b * 13
        if on == 1 then
            rectfill(x, y0, x + 10, y0 + 10, rgba(90, 230, 130))
        else
            rectfill(x, y0, x + 10, y0 + 10, rgba(60, 60, 80))
        end
    end
end

function game_loop()
    ioports.gpu.clear()

    for pad = 0, 3 do
        ioports.inp.gamepad = pad                -- select it first, every frame
        local x0 = pad * PAD_W
        local p  = pad + 1

        print(x0 + 8, 8, "PAD")
        print(x0 + 48, 8, pad)

        if ioports.inp.status then               -- a real boolean
            print(x0 + 90, 8, "ON")

            -- movement from the raw frame counters: > 0 means held
            if ioports.inp.left  > 0 then sq_x[p] = sq_x[p] - 3 end
            if ioports.inp.right > 0 then sq_x[p] = sq_x[p] + 3 end
            if ioports.inp.up    > 0 then sq_y[p] = sq_y[p] - 3 end
            if ioports.inp.down  > 0 then sq_y[p] = sq_y[p] + 3 end
            if sq_x[p] < MIN_X then sq_x[p] = MIN_X end
            if sq_x[p] > MAX_X then sq_x[p] = MAX_X end
            if sq_y[p] < MIN_Y then sq_y[p] = MIN_Y end
            if sq_y[p] > MAX_Y then sq_y[p] = MAX_Y end

            -- "== 1" is the frame a button went down: no state needed
            if ioports.inp.A == 1 then presses[p] = presses[p] + 1 end
            -- btnp() does the same with its own state; Start toggles ready
            if btnp(4, pad) then ready[p] = not ready[p] end

            draw_bits(x0 + 8, 40, ioports.inp.inputs)

            print(x0 + 8, 62, "A")
            print(x0 + 28, 62, ioports.inp.A)    -- frames held, or <= 0
            print(x0 + 8, 82, "B")
            print(x0 + 28, 82, ioports.inp.B)
            print(x0 + 80, 62, "HITS")
            print(x0 + 120, 62, presses[p])

            if ready[p] then
                rectfill(sq_x[p], sq_y[p], sq_x[p] + 15, sq_y[p] + 15, rgba(255, 210, 60))
            else
                rectfill(sq_x[p], sq_y[p], sq_x[p] + 15, sq_y[p] + 15, rgba(120, 170, 255))
            end
            if pad == 0 then update_menu() end
        else
            print(x0 + 90, 8, "--")
            print(x0 + 8, 130, "not connected")
        end
    end

    -- the menu (pad 0)
    for i = 1, #items do
        if i == cursor then
            ioports.gpu.multiply = rgba(255, 220, 0)
            print(20, 260 + i * 20 - 20, ">")
        end
        print(40, 260 + i * 20 - 20, items[i])
        ioports.gpu.multiply = 0xFFFFFFFF
    end
end
