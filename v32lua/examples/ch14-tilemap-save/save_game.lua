--#title "Ch14: a robust save record"

-- A five-word save record at the start of the data region:
--
--   position 0   MAGIC     identifies "a save from this game"
--   position 1   VERSION   layout version, bumped when the layout changes
--   position 2   best      best score
--   position 3   plays     number of times the game was started
--   position 4   checksum  of positions 0..3
--
-- Every value is kept below 65521 so the checksum arithmetic stays exact
-- in float32 (24-bit mantissa).

MAGIC       = 0x5E3A            -- any small, unlikely number
VERSION     = 1
SAVE_BASE   = 0
SAVE_WORDS  = 5
SCORE_MAX   = 60000

best        = 0
plays       = 0
score       = 0
status      = "NO SAVE"

-- position-weighted sum of the first four words, modulo a prime
function save_checksum()
    local s = 0
    for i = 0, SAVE_WORDS - 2 do
        s = (s * 31 + memcard.load(SAVE_BASE + i) % 65521) % 65521
    end
    return s
end

-- returns true when a valid record was found and loaded into best/plays
function load_game()
    if not ioports.mem.connected then
        status = "NO CARD"
        return false
    end
    if memcard.load(SAVE_BASE) ~= MAGIC then
        status = "EMPTY CARD"          -- never saved (or someone else's data)
        return false
    end
    if memcard.load(SAVE_BASE + 1) ~= VERSION then
        status = "OLD VERSION"         -- a migration would go here
        return false
    end
    if memcard.load(SAVE_BASE + 4) ~= save_checksum() then
        status = "CORRUPT"
        return false
    end
    best  = memcard.load(SAVE_BASE + 2)
    plays = memcard.load(SAVE_BASE + 3)
    status = "LOADED"
    return true
end

-- write the whole record in one frame; the checksum goes last
function save_game()
    if not ioports.mem.connected then
        status = "NO CARD"
        return false
    end
    memcard.save(MAGIC,   SAVE_BASE)
    memcard.save(VERSION, SAVE_BASE + 1)
    memcard.save(best,    SAVE_BASE + 2)
    memcard.save(plays,   SAVE_BASE + 3)
    memcard.save(save_checksum(), SAVE_BASE + 4)
    status = "SAVED"
    return true
end

function init()
    if ioports.mem.connected then
        memcard.title("V32LUA SAVE DEMO")  -- the card's own label
    end
    if load_game() then
        plays = plays + 1
    else
        best, plays = 0, 1
    end
    save_game()
end

function game_loop()
    ioports.gpu.clear("black")

    if btn(5) then score = score + 7 end          -- hold A to score
    if score > SCORE_MAX then score = SCORE_MAX end
    if btnp(4) then                                -- START: save
        if score > best then best = score end
        save_game()
    end

    print(8, 8,  "SAVE STATUS")
    print(130, 8, status)
    print(8, 28, "PLAYS")
    print(130, 28, plays)
    print(8, 44, "BEST")
    print(130, 44, best)
    print(8, 60, "SCORE")
    print(130, 60, score)
    print(8, 90, "HOLD A TO SCORE, START TO SAVE")
end
