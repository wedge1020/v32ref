// keyboard.cs: lines typed on a v32kbd keyboard with Console.ReadLine (chapter 10)
//   v32csharp keyboard.cs -o obj/keyboard.vbin --rom-xml=obj/keyboard.xml && ./Make.sh
#title "Keyboard"
using System;

static class Program
{
    static void Main()
    {
        Console.Write("Your name? ");
        string name = Console.ReadLine();
        Console.WriteLine($"Hello, {name}.");

        Console.Write("A number? ");
        if (int.TryParse(Console.ReadLine(), out int number))
            Console.WriteLine($"Twice that is {number * 2}.");
        else
            Console.WriteLine("That is not a number.");
    }
}
