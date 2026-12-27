// hello.cs: text on the console's screen (chapter 3)
//   v32csharp hello.cs -o obj/hello.vbin --rom-xml=obj/hello.xml && ./Make.sh
#title "Hello, world"
using System;

static class Program
{
    static void Main()
    {
        string name = "Vircon32";
        Console.WriteLine($"Hello, {name}!");
        for (int i = 1; i <= 3; i++)
            Console.WriteLine($"{i} x 7 = {i * 7}");
    }
}
