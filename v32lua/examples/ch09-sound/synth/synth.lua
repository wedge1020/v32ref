--#title "ch09 synth"
--#tone tunes "tune.tone"
--#sound TUNE "obj/tune.wav"

-- synth.lua -- one tune two ways: V32SYNTH notes, and the same tune recorded as a sound.
--
-- --#tone reads tune.tone: the song "theme" and the effects "coin" and "jump" become notes in
-- ROM, plus one short looped sound per waveform, and the synth plays them on SPU channels 4 to
-- 15, one frame at a time, at the end of each game_loop(). The recorded twin, obj/tune.wav, is
-- the same song played into a WAV by MEDIAtoVIRCON (see the Makefile): a 13.7 s track that
-- loops on channel 0, where music.play() puts it.
--
--   A  switch between the synth and the recording
--   B  coin effect     X  jump effect (both from the synth: they play over either one)

local recorded = false

function init()
    ioports.gpu.bgcolor = 0xFF281814
    synth.play(tunes.theme)
end

function game_loop()
    ioports.gpu.clear()

    if btnp(5) then
        recorded = not recorded
        if recorded then
            synth.stop(tunes.theme)
            music.play(TUNE, 0, true)        -- one pass of a looping song joins its own start
        else
            music.stop(0)
            synth.play(tunes.theme)
        end
    end
    if btnp(6) then synth.sfx(tunes.coin) end
    if btnp(7) then synth.sfx(tunes.jump) end

    if recorded then
        print(8, 8, "Playing: the recording (VSND, channel 0)")
    else
        print(8, 8, "Playing: V32SYNTH notes (channels 4-15)")
    end
    print(8, 28,  "A: switch   B: coin   X: jump")
    print(8, 56,  "In the cartridge:")
    print(8, 76,  "  V32SYNTH song      about 3 KB of notes")
    print(8, 96,  "  its 6 wave sounds  about 22 KB")
    print(8, 116, "  recorded song      2,419,632 bytes")

    -- channel map: one square per channel, lit when playing
    for ch = 0, 15 do
        ioports.spu.channel = ch
        local x = 8 + ch * 24
        if ioports.spu.state == 0x42 then
            rectfill(x, 160, x + 18, 178, rgba(90, 230, 130))
        else
            rectfill(x, 160, x + 18, 178, rgba(60, 60, 80))
        end
    end
    print(8, 186, "CHANNELS 0..15")
end
