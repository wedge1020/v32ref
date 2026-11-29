// cycles.hpp: CycleMeter, an RAII stopwatch for the console's cycle counter
//
//   int used;
//   {
//       CycleMeter meter(used);     // reads the counter now ...
//       work();
//   }                               // ... and stores the difference in `used` at the closing brace
//
// The counter restarts at 0 every frame (250,000 cycles), so a measured block must not
// span a frame boundary: call end_frame() just before it.
#pragma once
#include "time.h"

class CycleMeter {
public:
    CycleMeter(int &result) : out(result), start(get_cycle_counter()) { }

    ~CycleMeter() {
        out = get_cycle_counter() - start;
    }

private:
    int &out;
    int start;
};
