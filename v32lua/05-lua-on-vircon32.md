**English** | [Español](05-lua-on-vircon32.es.md) | [Français](05-lua-on-vircon32.fr.md)

# 5. Lua on Vircon32

v32lua compiles Lua to Vircon32 assembly language, which the assembler
turns into the cartridge's code. There is no
interpreter and no bytecode, so the Lua you write behaves like Lua in
most respects but differs in a handful of places that matter for games:
every number is a 32-bit float, nothing is garbage collected by
default, a few standard functions are missing, and many names you type
(`spr`, `btn`, `ioports.gpu.x`, ...) are not functions at all but
shorthand the compiler turns into hardware instructions.

This chapter is not a Lua course. It covers the subset of Lua you need
for game development and, more importantly, what is different here. If
you have never seen Lua, read a short tutorial first (the "Programming
in Lua" book is free online) and come back.

This document describes v32lua `20270101-release`. The language subset is
still growing, so where something is likely to change it says "at the
time of writing".

## Contents

- [The mental model](#the-mental-model)
- [Where code runs](#where-code-runs)
- [Values and types](#values-and-types)
- [Numbers](#numbers)
- [Strings](#strings)
- [Tables](#tables)
- [Functions, closures and multiple returns](#functions-closures-and-multiple-returns)
- [Locals and globals](#locals-and-globals)
- [Control flow](#control-flow)
- [Metatables](#metatables)
- [The standard library subset](#the-standard-library-subset)
- [What is not available](#what-is-not-available)
- [Intrinsics: names the compiler recognizes](#intrinsics-names-the-compiler-recognizes)
- [Raw color words and the nil caveat](#raw-color-words-and-the-nil-caveat)
- [Compiler quirks worth knowing](#compiler-quirks-worth-knowing)
- [A word about memory](#a-word-about-memory)
- [Putting it together](#putting-it-together)

## The mental model

Three facts explain most of what follows.

1. **Every value is one 32-bit word.** A number is a plain IEEE 754
   float32. Everything else (nil, booleans, strings, tables, functions)
   is packed into a bit pattern that a real float can never have (a
   "NaN box"), with a 22-bit address or small constant in the low bits.
   So a value costs one word of RAM wherever it lives, and arithmetic is
   the CPU's own float instruction with no unboxing step. The bit-level
   details are in the upstream
   [NaN_boxing.md](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md);
   you rarely need them.
2. **The compiler knows names.** `ioports.gpu.x = 10` is not a table
   write; it is one `OUT` instruction. `spr(...)`, `btn(...)`,
   `music.play(...)` and friends are likewise recognized by name and
   turned into inline code or a call to a built-in routine. These are
   called *intrinsics* (see below).
3. **By default, the heap only grows.** Tables, runtime-built strings and
   closures are carved from RAM by a bump allocator, and nothing is freed
   unless you turn on a [heap mode](13-memory-and-arenas.md#choosing-a-heap-mode). That is fine for a game that allocates its tables up front and
   reuses them, and fatal for one that builds new tables and strings
   every frame. See [A word about memory](#a-word-about-memory).

> [!NOTE]
> Because the compiler generates code from names, a typo in an
> `ioports` property or a call to a function that does not exist is a
> *compile-time* error, not a runtime surprise. Read the compiler's
> messages; they are usually precise.

## Where code runs

A program is a set of top-level declarations plus entry points. The
compiler needs at least one of `main()` or `game_loop()` (chapter 6
covers the difference) and optionally `init()`.

```lua
speed = 2.5                 -- a global, initialized before anything runs
local lives = 3             -- a chunk-level local: also stored as a global

function init()             -- runs once, before main()/game_loop()
    ioports.gpu.bgcolor = 0xFF003366
end

function game_loop()        -- runs once per frame
    -- ...
end
```

Top-level statements (the `speed = 2.5` line above, or a table
constructor) run once at start-up, before `init()`. Use them for
constants, tables and function definitions. Put anything that draws or
reacts to input inside a function.

Two details to remember:

* A `local` declared at the top level of the file (outside every
  function) is **promoted to a global**: its storage would otherwise be
  a stack slot in a frame that has already returned. It still behaves
  as a local for scoping, and the same holds for top-level locals pulled
  in with `--#include`.
* A `local` inside a bare `do ... end`, or inside an `if`/`while`/`for`
  body at chunk level, that a function later reads is not diagnosed at
  the time of writing. Declare such variables at the top level of the
  file, or inside the function.

## Values and types

| Type | Examples | Notes |
|---|---|---|
| `nil` | `nil` | Absent value. Storing `nil` in a table deletes the key. |
| `boolean` | `true`, `false` | Only `nil` and `false` are false. |
| `number` | `3`, `-0.5`, `0xFF`, `1e-3` | Float32. No integer subtype. ([Integer mode](16-advanced-features.md#integer-mode---int) makes them all integers.) |
| `string` | `"hi"`, `'hi'`, `[[long]]` | Immutable; see [Strings](#strings). |
| `table` | `{}`, `{1, 2}`, `{x = 1}` | The only data structure. |
| `function` | `function() end` | First-class; closures supported. |

`type(v)` returns the usual names (`"number"`, `"string"`, `"table"`,
`"function"`, `"boolean"`, `"nil"`). There is no `userdata` and no
`thread`.

> [!WARNING]
> **Zero is true.** As in all Lua, `0` and `""` are truthy. This bites
> on Vircon32 because many hardware ports return plain integers:
> `if ioports.inp.left then` is *always* true, even when the button is
> up, because a released button reads as a number `<= 0`. Compare
> explicitly (`if ioports.inp.left > 0 then`) or use `btn()`, which
> returns a real boolean. Ports that are genuinely boolean
> (`ioports.inp.status`, `ioports.mem.connected`, ...) already return
> `true`/`false`.

## Numbers

There is exactly one number type: IEEE 754 single precision. This one
decision shapes the rest of the section.

**Precision.** A float32 has 24 significant bits. Whole numbers are
exact up to 2^24 = 16,777,216; above that, adding 1 can leave the value
unchanged (`16777216 + 1` is still `16777216`). Fractions are never
exact in binary, so do not compare computed floats with `==`; compare
ranges (`x >= 100`) or work in whole units. This is plenty for
coordinates, health, scores and frame counters, and not enough for
timestamps in milliseconds or for packing a 32-bit value in a Lua
number.

> [!NOTE]
> This chapter describes the default, **float mode**. The option `--int`
> compiles a program with 32-bit integers instead, which keeps all 32 bits
> and changes what `/` does. It is described in
> [chapter 16](16-advanced-features.md#integer-mode---int).

**Operators.** `+ - * /` map directly to the CPU's float instructions.
The others have Lua's meanings, which differ from C:

| Expression | Result | Note |
|---|---|---|
| `7 // 2` | `3` | Floor division (a float divide, then floor). |
| `-7 // 2` | `-4` | Rounds toward minus infinity, not toward zero. |
| `-7 % 3` | `2` | `a % b` is `a - floor(a / b) * b`: the sign follows `b`. |
| `math.fmod(-7, 3)` | `-1` | The C-style remainder, if you want it. |
| `2 ^ 10` | `1024` | Exponentiation. |
| `5 / 0` | very large positive number | See below. |
| `5 % 0` | `0` | No error. |

**Division by zero does not fail.** Real Lua gives `inf` or `nan`. Here
those bit patterns would collide with the tags used for strings and
tables, and the Vircon32 CPU raises a hardware error on a divide by
zero, so the compiler substitutes finite answers: `x / 0` and `x // 0`
give plus or minus `math.huge` (which here is a large finite number,
about 3.4e15, not a true infinity; a float32 can hold larger ones),
`x % 0` gives `0`, and
`math.log(0)`, `math.sqrt(-4)` and similar cases give finite
stand-ins. The full table is in upstream
[NaN_boxing.md](https://github.com/wedge1020/v32lua/blob/main/doc/NaN_boxing.md#arithmetic-with-no-boxable-answer).
The practical rule: a divide by zero will not crash your game, but the
number it produces is meaningless, so guard it.

**Arithmetic on non-numbers is not checked.** A numeric string is
converted (`"5" + 1` is `6`), as in Lua. `nil + 1` or `"abc" + 1` does
*not* raise an error; the result is simply meaningless. The one
exception is the numeric `for` loop, which stops with a runtime error
screen (`'FOR' LIMIT MUST BE A NUMBER`) if its start, limit or step is
not a number.

**Bitwise operators** (`& | ~ << >>`, unary `~`) exist, work on 32-bit
words and convert back to float32. Operands are floored and taken
modulo 2^32, `>>` is a logical shift, and the result keeps only 24
significant bits, so masks like `0xFF000000` are exact but `0xDEADBEEF`
is rounded. Expressions of literals fold at compile time.

**Integer ports truncate.** Hardware ports that hold integers
(`ioports.gpu.x`, `region`, `minX`, ...) convert whatever number you
write with a truncation toward zero:

```lua
ioports.gpu.x = 12.7     -- stores 12
ioports.gpu.x = -12.7    -- stores -12 (toward zero, not floor)
```

A numeric *literal* is stored as its exact 32-bit word instead, which
is why `ioports.gpu.bgcolor = 0xFF003366` works even though that value
does not fit a float32 exactly. Floats you compute are different; see
[Raw color words](#raw-color-words-and-the-nil-caveat). Float ports
(`gpu.scaleX`, `gpu.angle`, `spu.chanvolume`, ...) store the number as
is.

**Text form.** Converting a number to a string (`tostring`,
concatenation, `print`) shows whole numbers without a decimal point
(`5`, not `5.0`) and other numbers with up to six fractional digits and
no trailing zeros (`0.5`, `2.25`).

**Literals.** Decimal, hexadecimal (`0xFF`) and exponent forms
(`1e-3`, `2.5E4`) are accepted. There is no `'x'` character literal; use
`string.byte("x")` or the numeric code.

## Strings

Strings are immutable sequences of character codes, compared by
content (`"a" .. "b" == "ab"` is true, and strings work as table keys by
content). There are two kinds in memory, and the difference matters:

* **ROM strings.** Every string literal in your source is collected at
  compile time, de-duplicated, and stored in the cartridge ROM. They use
  no RAM, and printing or comparing them is cheap.
* **RAM strings.** Anything built while the game runs (`..`,
  `string.sub`, `string.format`, `tostring` of a number you keep, ...) is
  allocated on the heap, at roughly one word per character plus a small
  header, and is **never freed** in the default mode.

```lua
local title = "GAME OVER"                 -- ROM: free
local msg   = "Score: " .. score          -- RAM: allocates each time it runs
```

So concatenation inside a per-frame loop is a slow leak: 60 new strings
a second. Three habits avoid it:

* Build a string once and reuse it (when the score changes, not every
  frame).
* Print the label and the number separately. `print(x, y, score)` with
  a number converts it in a scratch buffer and allocates nothing
  permanent.
  ```lua
  print(10, 10, "SCORE")
  print(90, 10, score)         -- no allocation
  ```
* Use `--gc arena` and wrap the frame in `arena.mark()` /
  `arena.release(m)`, or let the collector of `--gc marksweep` clean up
  (chapter 13).

`#s` is the length. There is no `s[i]`; use `string.sub(s, i, i)` or
`string.byte(s, i)`. Characters are codes in the BIOS font's
Windows-1252-like range, not UTF-8, so keep source strings to ASCII
unless you know the font has the glyph.

String methods work on values: `s:sub(2, #s)`, `("abc"):upper()`,
`s:len()`. See the [library list](#the-standard-library-subset) for what
each function actually supports; `find` and `gsub` are plain substring
operations, not pattern matchers.

## Tables

Tables are arrays and dictionaries at once, with the implementation
split accordingly:

* **Array part.** Integer keys `1, 2, 3, ...` live in a plain word
  array that grows by doubling. Reads and writes are O(1).
* **Hash part.** Everything else (string keys, fractional or negative
  numbers, tables as keys, large gaps) lives in an open-addressing hash
  table. String keys hash by *content*, and literal keys carry a hash
  precomputed by the compiler, so `obj.field` is fast.

```lua
local list = {10, 20, 30}
list[#list + 1] = 40            -- append: O(1)
local pos = {x = 3, y = 4}      -- hash part
pos.z = 5
pos.x = nil                     -- delete a key
```

`#t` gives the length of the sequence part, as in Lua: reliable for
tables without holes (`{1, 2, 3}`), undefined-ish for tables with
`nil` gaps. Use a separate count variable if you need holes.

`ipairs(t)` walks `1, 2, 3, ...` until the first `nil`; `pairs(t)`
visits every key in an unspecified order (do not depend on it). Both
compile to dedicated runtime iterators; there is no `next()` function to
call by hand. Custom iterators (`for x in iter, state, init do`) work too.

`table.insert`, `table.remove`, `table.sort` (with an optional compare
function), `table.concat`, `table.unpack`, `table.pack` and `table.move`
are available. Note that there is **no bare `unpack`**; write
`table.unpack`.

Creating a table allocates, so create game objects in `init()` and reuse
them (a pool with an `active` flag is the classic pattern) rather than
making `{x=..., y=...}` every frame.

## Functions, closures and multiple returns

```lua
local function clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

local function minmax(a, b)            -- several results
    if a < b then return a, b end
    return b, a
end
local lo, hi = minmax(9, 4)            -- 4, 9
```

* **Multiple returns.** The first three values come back in registers
  and any more go through a small reserved buffer. A call or `...` as the
  *last* item of a list expands to all its values (`f(a, g())`,
  `{g()}`, `return x, ...`), up to **32 values**; beyond that they are
  dropped.
* **Varargs.** `function f(...)` works, but there is no `select()`.
  Collect with `local t = {...}` and use `#t` and `t[i]` (the
  [example](#putting-it-together) does this).
* **Closures.** A function can capture the locals around it. Captured
  variables are shared between the closures that capture them, exactly
  as in Lua:
  ```lua
  local function counter()
      local n = 0
      return function() n = n + 1; return n end
  end
  local next_id = counter()
  next_id()      -- 1
  next_id()      -- 2
  ```
  A closure is a heap record, so creating closures in a hot loop has the
  same cost as creating tables.
* **Methods.** `function Obj.f(a) end` and `function Obj:f(a) end` are
  sugar for storing a function under a key; `obj:f(x)` passes `obj` as
  the hidden first argument `self`.
* **Recursion** works. Each call uses stack, and the stack lives in the
  same 4M-word RAM as the heap, so very deep recursion is a bad idea.
* **Function names are globals.** `function f() end` at the top level
  creates a global; a `local function` stays local.

`return` with no value is allowed anywhere (including `main()` and inside
`if` or loops) and returns `nil`.

## Locals and globals

Globals live at fixed RAM addresses; locals live in the function's stack
frame. Both are a single load or store, so the speed difference is
small, but locals are still the better default:

* A local that the compiler can see only ever holds numbers lets it skip
  the "is this really a number?" check on arithmetic. A global can hold
  anything, so arithmetic on a global carries a few extra instructions
  to detect (and convert) a numeric string.
* Locals keep names out of the global namespace, where they could collide
  with intrinsics or with names in `--#include`d files.

Use globals for state that must live across frames and functions
(`player`, `score`, tables), and locals for everything temporary. Top-level
`local` declarations (promoted to globals, above) are a good middle
ground for module-private state in a single file.

> [!TIP]
> Hot loops benefit from caching a table field or a long path in a local:
> `local px = player.x` once, then use `px`, rather than indexing the
> table five times.

## Control flow

All of Lua's control flow is available: `if / elseif / else`,
`while`, `repeat ... until`, numeric `for i = a, b [, step]`, generic
`for k, v in ...`, `break`, `goto` and `::labels::` (the usual
`goto continue` idiom works, including the same label name in several
loops). `and`/`or` short-circuit and return the operand, so
`x = x or 10` works as defaults.

The numeric `for` evaluates its limit and step once, and the loop
variable is a copy: assigning to `i` inside the body does not change the
iteration. A step of 0 is not an error here.

## Metatables

`setmetatable`, `getmetatable`, `rawget`, `rawset`, `rawlen` and
`rawequal` are supported, with these metamethods:

| Event | Supported |
|---|---|
| `__index` (table or function) | yes, chains work |
| `__newindex` (table or function) | yes, for keys the table does not have |
| `__call` | yes |
| `__tostring`, `__len`, `__metatable` | yes |
| `__add`, `__sub`, `__mul`, `__eq`, `__lt`, `__le`, `__concat`, `__unm`, ... | **no** |

Operators compile to bare float instructions; checking each operand for a
table would slow all arithmetic down, so operator overloading is simply
not there. A vector class needs method calls (`a:add(b)`) rather than
`a + b`. Class patterns are covered in chapter 15.

```lua
Vec = {}
Vec.__index = Vec
function Vec.new(x, y) return setmetatable({x = x, y = y}, Vec) end
function Vec:len2() return self.x * self.x + self.y * self.y end

local v = Vec.new(3, 4)
local n = v:len2()          -- 25
```

## The standard library subset

At the time of writing:

| Library | Available |
|---|---|
| base | `type tostring tonumber pairs ipairs setmetatable getmetatable rawget rawset rawlen rawequal` |
| `math` | `abs acos asin atan atan2 ceil cos cosh deg exp floor fmod frexp ldexp log log10 max min modf pow rad random randomseed sin sinh sqrt tan tanh`, constants `pi huge e` |
| `string` | `byte char find format gsub len lower rep reverse sub upper` |
| `table` | `concat insert move pack remove sort unpack` |
| `system` | `wait halt date time frames cycles` (Vircon32-specific; chapter 6) |

Notes on the ones that are not quite what you expect:

* `string.find(s, pat)` and `string.gsub(s, pat, repl)` do a **plain
  substring** search or replace. There are no Lua patterns, no captures,
  `find` returns only the start index, and there is no `init` argument.
  `string.match` and `string.gmatch` do not exist. For parsing, loop with
  `string.byte`/`string.sub`.
* `string.format` supports `%d %i %u %f %e %g %s %c %q %x %X` and `%%`,
  with width, precision and the `-` and `0` flags. The `+`, space and `#`
  flags are not recognized. Call it as `string.format(...)`, not as a
  method.
* `math.random()` returns a float in `[0, 1)`; `math.random(n)` an
  integer in `[1, n]`; `math.random(m, n)` an integer in `[m, n]`. It
  reads the console's hardware RNG, so the sequence is identical on every
  boot until you seed it (chapter 6).
* `math.pi` is 3.14159...; the trig functions work in radians.
* `table.sort` needs a compare function that is a strict "less than"
  (`a < b`, never `<=`), as in standard Lua.
* `tostring` and `tonumber(s [, base])` work as in Lua.

## What is not available

These are not (yet) implemented. Nearly all of them stop the compile with
an error, so you find out immediately.

| Missing | Why / what to do instead |
|---|---|
| `pcall`, `error`, `assert` | No exception machinery. Validate inputs and return `nil`/`false` and check them. Use [`ioports`/`print`](#intrinsics-names-the-compiler-recognizes) to show a debug message. |
| `coroutine.*` | Not implemented. Write a state machine: a variable holding the current state and a function per state (chapter 6). |
| `select`, `next` | Use `local t = {...}` with `#t`, and `pairs`. |
| bare `unpack` | `table.unpack`. |
| `string.match`, `string.gmatch` | Loop with `string.byte` / `string.sub`, or `string.find` for a fixed substring. |
| Pattern characters in `find`/`gsub` | The pattern is always literal text. |
| `os.*`, `io.*`, `debug.*`, `utf8.*`, `package.*` | There is no OS, file system, debugger, Unicode library or module system: a compile error. Use `system.date()` / `system.time()` for the clock, `memcard.*` for storage (chapter 14), `print(x, y, v)` for output and for showing a value, the v32sim debugger for tracebacks and breakpoints, `--#include` instead of `package`. |
| `require`, `dofile`, `load` | Use `--#include "file.lua"`, a compile-time paste (chapter 15). |
| `__add`, `__eq`, `__lt`, `__concat`, ... | Use named methods. |
| `("%d"):format(x)` | A compile error when the receiver is a string literal; use `string.format("%d", x)`. |
| `collectgarbage()` | A compile error unless the program is compiled with `--gc marksweep`; see [chapter 13](13-memory-and-arenas.md#the-garbage-collector---gc-marksweep). |

The reads of the `os`, `io`, `coroutine`, `debug`, `utf8` and `package` libraries
are compile errors, with a message that names the replacement (the `debug`,
`utf8` and `package` ones are new in v32lua `20261128-dev`; before it they
compiled and failed at run time):

```text
[Semantic Error] on line 3: 'os.time' is not supported: v32lua has no 'os' library (there is no operating system on the console: for the clock use system.time() / system.date() or ioports.tim.*, for the frame count system.frames()). A program that defines its own 'os' table is not affected
[Semantic Error] on line 3: 'io.write' is not supported: v32lua has no 'io' library (there are no files or standard streams: draw text with print(x, y, text), persistent data goes through the memory card (memcard.*)). A program that defines its own 'io' table is not affected
[Semantic Error] on line 3: 'coroutine.create' is not supported: v32lua has no 'coroutine' library (coroutines are not implemented: use a state variable that is updated every frame (or a closure that keeps its own state)). A program that defines its own 'coroutine' table is not affected
[Semantic Error] on line 3: 'debug.traceback' is not supported: v32lua has no 'debug' library (for tracebacks and breakpoints use the v32sim debugger, for arena escapes build with --gc-check, to show a value use print(x, y, value)). A program that defines its own 'debug' table is not affected
[Semantic Error] on line 2: 'utf8.len' is not supported: v32lua has no 'utf8' library (strings are plain bytes, one per character: use string.byte, string.sub and # instead). A program that defines its own 'utf8' table is not affected
[Semantic Error] on line 2: 'package.path' is not supported: v32lua has no 'package' library (there are no modules: use --#include "file.lua" to paste a file in before compiling). A program that defines its own 'package' table is not affected
[Semantic Error] on line 3: string method ':format()' is not supported (the string methods are len, sub, upper, lower, rep, byte, find, reverse and gsub); use string.format(fmt, ...) instead of (fmt):format(...)
```

Any read counts, not only calls: `if os then` is the same error
(`'os' is not supported: ...`), so you cannot test for the library. Two
limits to know:

- A program that defines its own `os`, `io`, `coroutine`, `debug`, `utf8` or `package` is not
  affected: an assignment to a global of that name, or a local or
  parameter called that, makes it your table (`os = { time = ... }` and
  then `os.time()` compiles).
- The string-method check applies to a **string literal** receiver
  only, `("%d"):format(x)`. `s:format(x)` on a variable still compiles,
  and stops the cartridge at run time with the red `V32LUA PANIC` screen
  (`RUNTIME ERROR: ATTEMPT TO INDEX A NON-TABLE VALUE`); write
  `string.format(s, x)`. Other unknown dotted names (a misspelt
  `bogus.thing()`) are not diagnosed either: they compile into a lookup
  of a global table that does not exist, and end in the same panic
  screen when they run.

`print` is also not Lua's `print`: it takes the screen position first,
`print(x, y, value)`, and draws with the BIOS font (chapter 7). There is
no `printf` and no stdout.

## Intrinsics: names the compiler recognizes

An **intrinsic** is a name the compiler turns into inline instructions
or a call to a built-in routine, with no Lua function or table behind it.
The big families are:

| Family | Examples | Becomes |
|---|---|---|
| `ioports.*` | `ioports.gpu.x`, `ioports.inp.left`, `ioports.spu.volume` | One `IN`/`OUT` instruction per read or write (plus a float/integer conversion) |
| `system.*` | `system.wait()`, `system.frames`, `system.cycles` | `WAIT`, `HLT`, timer port reads |
| graphics | `spr`, `rect`, `rectfill`, `print`, `rgba`, `color`, `hex` | Inline GPU sequences or a built-in routine |
| input | `btn`, `btnp`, `key`, `keyp`, `kbd.*`, `mouse`, `mouse.*` | Port reads (and a little state) |
| sound | `music.*`, `sfx.*` | Straight-line `OUT` sequences when arguments are known at compile time |
| data | `tilemap.*`, `memcard.*`, `arena.*` | Built-in routines |
| `math.*`, `string.*`, `table.*` | `math.floor`, `string.sub`, ... | Inline instructions or runtime routines |

The reference for each is in [api/native-api.md](api/native-api.md) and
upstream
[API.md](https://github.com/wedge1020/v32lua/blob/main/doc/API.md). What
you need to know here are the consequences of the idea:

* **Typos are caught.** An unknown `ioports` category or property is a
  compile error that lists the valid names. Writing to a read-only port
  or reading a write-only one is an error too.
* **They are resolved by name, at compile time.** `ioports.gpu.x` is not
  a table lookup, and there is no `ioports` table behind the name to pass
  around. Do not try to alias a prefix with `local g = ioports.gpu`
  (the compiler does not stop you, but nothing real is stored); always
  spell out the whole path. Likewise music/sfx *aliases* are names,
  not values (`play = music.play` makes `play(...)` an alias, but you
  cannot put `music.play` in a table or pass it to a function).
* **Your own function wins.** Defining a function with the same name
  *replaces* the intrinsic. This is deliberate, for porting code and for
  overriding behaviour:
  ```lua
  function spr(id, x, y)      -- now every spr(...) calls this one
      print(x, y, id)
  end
  ```
  The same goes for `rgba`, `color`, `rect`, `rectfill`, `mouse`, `kbd`
  and the rest. The flip side is an accidental clash: if you name a
  global function or variable `rect`, `color`, `btn` or `spr` for your
  own purposes, you have just disabled the built-in. Pick other names
  (`draw_rect`, `tint`) unless you mean it.
* **Which API is active matters.** The names above are the *native*
  Vircon32 API. With `--#api "pico8"` or `--#api "tic80"`, `spr`, `btn`,
  `print`, `rect` and others become that console's functions instead (see
  [api/pico8-api.md](api/pico8-api.md) and
  [api/tic80-api.md](api/tic80-api.md)).

## Raw color words and the nil caveat

Colors are 32-bit words in `0xAABBGGRR` order (chapter 7). `rgba()`,
`color()` and `hex()` return the *raw word*, not a Lua number. A raw
word whose top bits happen to equal one of the language's tags **is**
that value to the rest of the program: `rgba(0, 0, 192, 255)` is
`0xFFC00000`, which is `nil`, and anything of the form `0xFF8xxxxx`
looks like a table.

Passing such a word straight into a call or port (`spr(...)`,
`ioports.gpu.multiply = rgba(...)`) is always safe, because it is only
copied. Trouble starts when you *store or test* it:

```lua
local c = rgba(0, 0, 192, 255)   -- c reads as nil!
if c then ... end                -- takes the false branch
colors[1] = c                    -- nil value: deletes the key
```

The safe idiom is to keep the **components** (three or four plain
numbers) and call `rgba()` where you draw. If you need a table of
colors, store packed colors as *numbers* in decimal or hex and wrap each
use in `color(n)`; details and the float32 24-bit precision limit are in
chapter 7.

## Compiler quirks worth knowing

* **Entry points are required.** A program needs `main()` or
  `game_loop()`; without one it is a compile error. If both exist,
  `main()` runs and `game_loop()` is never called.
* **`print` takes `x, y` first.** `print(10, 10, "hi")`.
* **A warning is not an error.** A `main()` with no `system.wait()` or
  `ioports.gpu.sync()` draws a semantic warning: without a `WAIT`, the
  program races through frames or stops.
* **Fixed layout.** The program ROM page is limited: function code must
  fit in the first 2M words and strings and data in the first 4M words
  of the program ROM. Textures and sounds do not count. You will not
  reach this in a normal game; the start-up code checks it and shows a
  `CART ERROR` screen if you do.
* **No integer type.** `3` and `3.0` are the same number. Table keys
  `1` and `1.0` are the same key. (In [integer
  mode](16-advanced-features.md#integer-mode---int) there are only integers,
  plus the floats you ask for.)
* **Reserved RAM.** Address 0 is the heap pointer, 1 and 2 are scratch,
  globals start at 3. You never touch these unless you write assembly
  (chapter 16).
* **Warnings you can silence.** `-w` suppresses all warnings; it is
  better to read them once than to hide them.

## A word about memory

By default the heap is a **bump allocator with no garbage collector**:
every table, runtime string and closure you create stays until the
console is reset. The runtime does reuse the blocks that a growing table
abandons, but a dead table is never recycled.

The consequence for style is simple: allocate in `init()` or at level
load, reuse objects in the frame loop, and do not build strings or
tables per frame. If you need per-frame temporary data, the opt-in
`--gc arena` mode lets you mark the heap, allocate freely, and free
everything since the mark in one step. The other opt-in mode, `--gc
marksweep`, is a garbage collector: it needs no change to the program and
costs a pause now and then. All of it, with the numbers, the `arena.*` API,
`collectgarbage()` and the `--gc-check` debugging aid, is in
[chapter 13](13-memory-and-arenas.md).

## Putting it together

[`examples/ch05-lua-tour/lua_tour.lua`](examples/ch05-lua-tour/lua_tour.lua)
is a text-only program with no assets that exercises the pieces above:
floor division and modulo on negatives, division by zero, the 2^24
precision limit, table appends and `ipairs`/`pairs`, a closure counter,
a tiny `Vec` class with `__index`, varargs collected into a table, and
`string.format`. It builds its output lines once, before the frame
loop, and the loop only prints them, which is the memory-friendly
pattern described above. It compiles as is:

```sh
v32lua --no-build-scripts -o obj/lua_tour.asm lua_tour.lua
```

<details>
<summary>Listing: lua_tour.lua</summary>

```lua
--#title "Lua tour"
--#version "1.0"

-- numbers ----------------------------------------------------------------
local function numbers()
    local a = 7 // 2          --  3  floor division
    local b = -7 // 2         -- -4  rounds toward minus infinity
    local c = -7 % 3          --  2  the result takes the sign of the divisor
    local d = 5 / 0           -- a huge finite number, not an error
    local e = 5 % 0           --  0
    local big = 16777216 + 1  -- 16777216: float32 cannot hold 2^24 + 1
    return a, b, c, d, e, big
end

-- tables -----------------------------------------------------------------
local function tables()
    local list = {10, 20, 30}
    list[#list + 1] = 40              -- append
    local sum = 0
    for i, v in ipairs(list) do sum = sum + v end
    local pos = {x = 3, y = 4}
    local n = 0
    for k, v in pairs(pos) do n = n + 1 end
    return sum, n, #list
end

-- closures and upvalues ---------------------------------------------------
local function counter()
    local n = 0
    return function()
        n = n + 1
        return n
    end
end

-- metatables: a tiny class -------------------------------------------------
Vec = {}
Vec.__index = Vec
function Vec.new(x, y) return setmetatable({x = x, y = y}, Vec) end
function Vec:len2() return self.x * self.x + self.y * self.y end

-- varargs without select() --------------------------------------------------
local function sum_all(...)
    local t = {...}
    local s = 0
    for i = 1, #t do s = s + t[i] end
    return s
end

function main()
    local a, b, c, d, e, big = numbers()
    local s, n, len = tables()
    local next_id = counter()
    next_id()
    next_id()
    local v = Vec.new(3, 4)

    -- Build every line of text ONCE (concatenation allocates).
    local lines = {}
    local function row(text) lines[#lines + 1] = text end
    row("7 // 2 = " .. a .. ", -7 // 2 = " .. b .. ", -7 % 3 = " .. c)
    row("5 / 0 = " .. d)
    row("5 % 0 = " .. e .. ", 2^24 + 1 = " .. big)
    row("sum " .. s .. ", pairs " .. n .. ", # " .. len)
    row("counter " .. next_id() .. ", len2 " .. v:len2())
    row("sum_all " .. sum_all(1, 2, 3, 4))
    row(string.format("%5.2f|%04d|%s|%x", 3.14159, 42, "hi", 255))

    while true do
        ioports.gpu.clear(0, 0, 48)
        for i = 1, #lines do
            print(10, i * 20 - 10, lines[i])   -- drawing a ready string is free
        end
        system.wait()
    end
end
```

</details>

Expected output: seven
lines of text on a dark blue background. The first shows `3`, `-4` and
`2`; the third shows `0` and `16777216`; the fourth `100`, `2`, `4`;
the fifth `3` and `25`; the sixth `10`.

---

← [4. The build pipeline](04-build-pipeline.md) · [Index](README.md) · [6. Game loop and timing](06-game-loop-and-timing.md) →
