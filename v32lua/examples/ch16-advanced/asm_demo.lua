--#title "Ch16: inline assembly"

total = 0

-- {name} is replaced by the variable's memory operand: [BP+n] for a
-- parameter, [BP-n] for a local, [var_name] for a global.
function add_one_and_a_half(x)
    __asm__("MOV R0, {x}\nFADD R0, 1.5\nMOV {x}, R0")
    return x
end

function bump_total()
    __asm__("MOV R0, {total}\nFADD R0, 1\nMOV {total}, R0")
end

function main()
    local v = 2
    while true do
        v = add_one_and_a_half(v)
        bump_total()
        ioports.gpu.clear("black")
        print(8, 8, v)
        print(8, 24, total)
        system.wait()
    end
end
