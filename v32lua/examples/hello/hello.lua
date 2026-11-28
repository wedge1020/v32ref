--#title "Hello Vircon32"
--#version "1.0"

-- The simplest cartridge: a main() that draws a line of text every
-- frame, forever.
function main()
    while true do
        ioports.gpu.clear("black")
        print(260, 170, "Hello, Vircon32!")
        system.wait()               -- end of frame: wait for the next one
    end
end
