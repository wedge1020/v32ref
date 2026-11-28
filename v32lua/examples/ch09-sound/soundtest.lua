--#title "Sound test (chapter 9)"
--#version "1.0"
--#sound BEEP "assets/beep.wav"
--#sound COIN "assets/coin.wav"
--#sound LOOP "assets/loop.wav"

-- A: beep          B: coin pitched up      X: beep pitched down
-- Start: pause / resume the music           Y: restart the music
-- Up / Down: music volume                   L / R: music speed (pitch)
-- The 16 squares show the state of each SPU channel.

local music_vol   = 0.6
local music_speed = 1.0

local function start_music()
    music.play(LOOP, 0, true, music_vol)        -- channel 0, looping
    ioports.spu.channel = 0
    ioports.spu.chanspeed = music_speed         -- music.play() has no speed argument
end

function init()
    ioports.gpu.bgcolor = 0xFF101830
    start_music()
end

function game_loop()
    ioports.gpu.clear()

    -- effects: sfx.play(sound [, channel [, volume [, speed]]])
    if btnp(5) then sfx.play(BEEP) end
    if btnp(6) then sfx.play(COIN, nil, 1.0, 1.5) end
    if btnp(7) then sfx.play(BEEP, nil, 1.0, 0.5) end

    -- music transport
    if btnp(4) then
        if music.playing(0) then music.pause(0) else music.resume(0) end
    end
    if btnp(8) then
        music.stop(0)
        start_music()
    end

    -- volume and speed, repeating while held (frame counters, chapter 8)
    local changed = false
    if ioports.inp.up   > 0 and music_vol   < 2.0 then music_vol   = music_vol   + 0.02; changed = true end
    if ioports.inp.down > 0 and music_vol   > 0   then music_vol   = music_vol   - 0.02; changed = true end
    if ioports.inp.R    > 0 and music_speed < 2.0 then music_speed = music_speed + 0.01; changed = true end
    if ioports.inp.L    > 0 and music_speed > 0.5 then music_speed = music_speed - 0.01; changed = true end
    if changed then
        music.volume(music_vol, 0)
        ioports.spu.channel = 0
        ioports.spu.chanspeed = music_speed
    end

    -- status ------------------------------------------------------------------
    print(10, 10, "VOLUME")
    print(100, 10, music_vol)
    print(10, 30, "SPEED")
    print(100, 30, music_speed)

    ioports.spu.channel = 0
    local st = ioports.spu.state                -- 0x40 stopped, 0x41 paused, 0x42 playing
    if st == 0x42 then
        print(10, 50, "PLAYING")
    elseif st == 0x41 then
        print(10, 50, "PAUSED")
    else
        print(10, 50, "STOPPED")
    end

    -- position bar for the music (samples)
    ioports.spu.sound = LOOP
    local len = ioports.spu.length
    local pos = ioports.spu.chanpos
    rectfill(10, 90, 330, 100, rgba(50, 50, 70))
    rectfill(10, 90, 10 + 320 * pos / len, 100, rgba(90, 200, 255))

    -- channel map: one square per channel, lit when playing
    for ch = 0, 15 do
        ioports.spu.channel = ch
        local s = ioports.spu.state
        local x = 10 + ch * 24
        if s == 0x42 then
            rectfill(x, 130, x + 18, 148, rgba(90, 230, 130))
        elseif s == 0x41 then
            rectfill(x, 130, x + 18, 148, rgba(230, 200, 60))
        else
            rectfill(x, 130, x + 18, 148, rgba(60, 60, 80))
        end
    end
    print(10, 156, "CHANNELS 0..15")
end
