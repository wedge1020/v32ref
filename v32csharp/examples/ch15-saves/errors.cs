// errors.cs: finally, using and a failed run-time check, without --exceptions (chapter 15)
//   v32csharp errors.cs -o obj/errors.vbin --rom-xml=obj/errors.xml && ./Make.sh

#title "errors"

using System;

class Banner : IDisposable
{
    private readonly string name;

    public Banner(string name)
    {
        this.name = name;
        Console.WriteLine($"open {name}");
    }

    public void Dispose() => Console.WriteLine($"close {name}");
}

static class Program
{
    static int Half(int n)
    {
        try
        {
            return n / 2;
        }
        finally
        {
            Console.WriteLine($"finally: halved {n}");
        }
    }

    static void Main()
    {
        using (new Banner("intro"))
        {
            Console.WriteLine($"half is {Half(10)}");
        }

        using var level = new Banner("level");
        int[] lives = new int[3];
        for (int i = 0; i <= lives.Length; i++)     // one too far
        {
            lives[i] = 1;
            Console.WriteLine($"life {i}");
        }
        Console.WriteLine("not reached");
    }
}
