# v32ref: Vircon32 reference and tutorials

An   information-dense,  quick-reference   markdown-formatted  guide   to
Vircon32 development with its various tools.

Information  in  this   document  is  based  on   the  official  Vircon32
Specification  documents, and  the  Vircon32 source  code,  and has  been
cross-checked  against  the  stock DesktopEmulator  and  DevelopmentTools
sources  (`ComputerSoftware`)   and  ExtendedDevTools/v32tools  ([v32as],
[v32cc], [v32sim], [v32opt], [v32cxx]; see [Toolchain](#toolchain)). Most
images are from the specification documents.

This document is based on Vircon32 DevTools **v26.11.05** or later; older
versions will contain inconsistencies.

Conventions used throughout:

  * Vircon32 is a **32-bit, word-addressed** machine: there are no bytes.
    Every address, pointer, offset, size and count in this document is in
    **32-bit words**  unless it  says otherwise  (the cartridge/VTEX/VSND
    *file* offsets  in the  ROM header  are the  exception: those  are in
    bytes).

  * Integers  are 32-bit  two's  complement; floats  are IEEE-754  single
    precision. A register holds either, as a bit pattern: nothing but the
    instruction you choose says how it is interpreted.

  * For  assembly-language  references:  `DSTREG`   is  the  register  in
    the  first  operand  slot  (and,  for  most  instructions,  also  the
    destination);  `SRCREG`   is  the   register  in  the   second  slot;
    `Immediate` is a constant that follows the instruction word.

Beyond this reference, the repository hosts tutorial and guide series for
the community tools, each in its own directory:

| Guide | Covers |
| ----- | ------ |
| [v32lua/](v32lua/README.md) | making Vircon32 games in Lua with [v32lua]: installing, the build pipeline, graphics, input, sound, the native, PICO-8 and TIC-80 APIs, complete game tutorials (pong, snake, a scroller), arena memory management and advanced features |

Guides for v32as, v32cc, v32cxx, v32opt and v32sim are planned.

[v32lua]: https://github.com/wedge1020/v32lua
[v32as]: https://github.com/wedge1020/v32as
[v32cc]: https://github.com/wedge1020/v32cc
[v32sim]: https://github.com/g7n-org/v32sim
[v32opt]: https://github.com/wedge1020/v32opt
[v32cxx]: https://github.com/wedge1020/v32cxx

## Toolchain

| Tool        | Purpose                                                                  |
| ----------- | ------------------------------------------------------------------------ |
| `assemble`  | official assembler: `.asm` to `.vbin`                                    |
| `compile`   | official C compiler: `.c` to `.asm`                                      |
| `packrom`   | official packer: `.vbin` + textures + sounds to a `.v32` cartridge       |
| [v32as]     | assembler (C port, drop-in for `assemble`, plus macros and extensions)   |
| `v32ld`     | linker for `v32as -C` relocatable objects (ships with v32as)             |
| [v32cc]     | C compiler (stock dialect and ISO C, separate compilation, libc)         |
| [v32opt]    | peephole optimizer for generated assembly                                |
| [v32sim]    | text-mode debugger/simulator (breakpoints, watchpoints, screenshots)     |
| [v32lua]    | Lua compiler: `.lua` (or PICO-8 / TIC-80 cart) to `.asm` + cartridge XML |
| [v32cxx]    | C++ to C transpiler usable with the Vircon32 C compilers                 |

The  usual  flow  is  `compile` (or  hand-written  assembly)  to  `.asm`,
`assemble` to `.vbin`, then `packrom`  to a `.v32` cartridge (see [Packed
V32 ROM](#packed-v32-rom)).  `v32as -g` writes a  `.debug` file (address,
file, line, label) that [v32sim] loads for source-level display.

## System Quick Reference

| Attribute                   | Value                             |
| --------------------------- | --------------------------------- |
| VirconVersion               | 1                                 |
| VirconRevision              | 0                                 |
| FramesPerSecond             | 60                                |
| CyclesPerSecond             | 15,000,000                        |
| CyclesPerFrame              | CyclesPerSecond / FramesPerSecond |
| ScreenWidth                 | 640                               |
| ScreenHeight                | 360                               |
| GPUTextureSize              | 1024x1024                         |
| GPUMaximumCartridgeTextures | 256                               |
| GPURegionsPerTexture        | 4096                              |
| GPUPixelCapacityPerFrame    | 9 * ScreenPixels                  |
| GPUClearScreenPenalty       | -0.50f                            |
| GPUScalingPenalty           | +0.15f                            |
| GPURotationPenalty          | +0.25f                            |
| SPUMaximumCartridgeSounds   | 1024                              |
| SPUMaximumCartridgeSamples  | 1024 * 1024 * 256                 |
| SPUMaximumBiosSamples       | 1024 * 1024 * 1                   |
| SPUSoundChannels            | 16                                |
| SPUSamplingRate             | 44,100                            |
| SPUSamplesPerFrame          | SPUSamplingRate / FramesPerSecond |
| MaximumCartridgeProgramROM  | 1024 * 1024 * 128                 |
| MaximumBiosProgramROM       | 1024 * 1024 * 1                   |
| RAMSize                     | 1024 * 1024 * 4                   |
| MemoryCardSize              | 1024 * 256                        |
| MemoryBusSlaves             | 4                                 |
| ControlBusSlaves            | 8                                 |
| GamepadPorts                | 4                                 |

NOTE: `RAMSize`, `MemoryCardSize` and  the `MaximumProgramROM` values are
in  **words** (RAM:  4M words  =  16MB; memory  card: 256k  words =  1MB;
cartridge  ROM: 128M  words  = 512MB).  `CyclesPerFrame`  is 250,000  and
`SPUSamplesPerFrame` is 735.

NOTE: the  three GPU  "penalty" values  are not a  screen size:  see [GPU
pixel budget](#gpu-pixel-budget) for how they are applied.
