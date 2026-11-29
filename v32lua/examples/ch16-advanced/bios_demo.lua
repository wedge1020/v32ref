--#title "Ch16: a minimal BIOS"
--#texture FONT "assets/font.png"
--#sound CHIME "assets/chime.wav"

-- Build with:  v32lua -b bios_demo.lua
-- A BIOS needs error_handler(), exactly one --#texture and at most one
-- --#sound, and uses the native API. (The official packrom wants exactly
-- one sound as well, so this demo declares one.)

function error_handler()
    ioports.gpu.clear("red")
    while true do system.wait() end
end

function main()
    ioports.gpu.texture = FONT
    while true do
        ioports.gpu.clear("blue")
        print(8, 8, "HELLO FROM A BIOS BUILD")
        system.wait()
    end
end
