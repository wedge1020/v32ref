// delete.cs: what v32.Delete costs under --alloc=malloc as the heap fills (chapter 7)
//   v32csharp delete.cs -Wno-alloc -o obj/delete.vbin --rom-xml=obj/delete.xml && ./Make.sh
#title "delete"
using System;
using Vircon32;

class Thing { public int A, B; }

static class Program
{
    static Thing[] kept = new Thing[2000];
    static int count;

    static void Measure(int live)
    {
        while (count < live) kept[count++] = new Thing();
        Time.EndFrame();
        int start = Time.CycleCounter();
        var one = new Thing();
        int made = Time.CycleCounter();
        v32.Delete(one);
        int deleted = Time.CycleCounter();
        Console.WriteLine($"{live,12}{made - start,8}{deleted - made,10}");
    }

    static void Main()
    {
        Console.WriteLine("live objects     new    Delete");
        Measure(0);
        Measure(100);
        Measure(500);
        Measure(1000);
        Measure(2000);
    }
}
