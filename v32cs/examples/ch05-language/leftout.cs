// v32ref: expect-fail
// leftout.cs: constructs v32cs reports by name (chapter 5)
//   v32cs leftout.cs -o obj/leftout.vbin
#title "leftout"
using System;
using System.Linq;

static class Program
{
    static void Main()
    {
        int? best = null;
        var pair = (3, "gold");
        int Twice(int n) => n * 2;
        dynamic anything = 1;
        decimal price = 1;
    }
}
