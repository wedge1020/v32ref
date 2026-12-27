// native.cs: calling a C function, and reading and writing memory (chapter 16)
//   v32csharp native.cs -o obj/native.vbin --rom-xml=obj/native.xml && ./Make.sh

#title "native"

using System;
using Vircon32;

static class Clock
{
    [Native("get_time")] public static extern int SecondsToday();
}

static class Program
{
    static void Main()
    {
        int t = Clock.SecondsToday();
        Console.WriteLine($"time     {t / 3600:D2}:{t / 60 % 60:D2}:{t % 60:D2}");

        const int ProgramRom = 0x20000000;          // where the cartridge's program starts
        Console.WriteLine($"rom      {v32.Peek(ProgramRom):X8}");

        const int Spare = 0x00300000;               // high in RAM: nothing here reaches it
        v32.Poke(Spare, 1234);
        Console.WriteLine($"ram      {v32.Peek(Spare)}");
    }
}
