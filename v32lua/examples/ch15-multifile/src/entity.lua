-- entity.lua: a tiny class.  Entity is the "class table"; instances get it
-- as their metatable, so a method that is not found on the instance is
-- found on Entity (via __index).

Entity = {}
Entity.__index = Entity

-- constructor: ONE table allocation per entity (4 keys fit the first hash
-- block, 23 heap words).  Call it from init(), never per frame.
function Entity.new(region, x, y)
    local e = {region = region, x = x, y = y, on = false}
    return setmetatable(e, Entity)
end

function Entity:place(x, y)
    self.x, self.y, self.on = x, y, true
end

function Entity:draw()
    if self.on then
        spr(self.region, self.x, self.y)
    end
end

-- A subclass: Shot looks things up in Shot first, then in Entity.
Shot = setmetatable({}, {__index = Entity})
Shot.__index = Shot

function Shot.new(x, y)
    local s = Entity.new(REGION_SHOT, x, y)
    return setmetatable(s, Shot)
end

function Shot:update()
    if self.on then
        self.y = self.y - SHOT_SPEED
        if self.y < -16 then self.on = false end
    end
end
