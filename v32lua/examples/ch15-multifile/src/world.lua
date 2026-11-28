-- world.lua: the "module" pattern.  There is no require(), so a module is
-- one global table, filled by functions defined in an included file.
-- Other files call World.update(), World.draw() ...

World = {}

World.ship  = nil
World.shots = {}
World.foes  = {}
World.score = 0

function World.init()
    World.ship = Entity.new(REGION_SHIP, SCREEN_W // 2 - 8, SCREEN_H - 40)
    World.ship.on = true
    for i = 1, MAX_SHOTS do
        World.shots[i] = Shot.new(0, 0)
    end
    for i = 1, MAX_ENEMIES do
        World.foes[i] = Entity.new(REGION_ENEMY, 40 + i * 44, 40)
        World.foes[i].on = true
    end
end

function World.fire()
    for i = 1, MAX_SHOTS do
        local s = World.shots[i]
        if not s.on then
            s:place(World.ship.x + 6, World.ship.y - 8)
            return
        end
    end
end

local function overlap(a, b)
    return a.x < b.x + 14 and b.x < a.x + 14
       and a.y < b.y + 14 and b.y < a.y + 14
end

function World.update()
    local ship = World.ship
    if btn(0) and ship.x > 0 then ship.x = ship.x - SHIP_SPEED end
    if btn(1) and ship.x < SCREEN_W - 16 then ship.x = ship.x + SHIP_SPEED end
    if btnp(5) then World.fire() end

    for i = 1, MAX_SHOTS do
        local s = World.shots[i]
        s:update()
        if s.on then
            for j = 1, MAX_ENEMIES do
                local f = World.foes[j]
                if f.on and overlap(s, f) then
                    f.on, s.on = false, false
                    World.score = World.score + 10
                end
            end
        end
    end
end

function World.draw()
    ioports.gpu.clear("black")
    for i = 1, MAX_ENEMIES do World.foes[i]:draw() end
    for i = 1, MAX_SHOTS  do World.shots[i]:draw() end
    World.ship:draw()
    print(8, 8, "SCORE")
    print(64, 8, World.score)
end
