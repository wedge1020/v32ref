--#title "Ch16: codegen demo"

-- Small functions of the form "return <expression>" are expanded in place
-- at the call site; other named functions are called directly.
function sq(x)      return x * x end
function dist2(a, b) return sq(a) + sq(b) end

function step(n)
    local acc = 0
    for i = 1, n do
        acc = acc + dist2(i, 2)
    end
    return acc
end

function main()
    local t = step(10)
    ioports.gpu.clear("black")
    print(8, 8, t)
    while true do system.wait() end
end
