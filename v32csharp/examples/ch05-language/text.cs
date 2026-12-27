// text.cs: strings, interpolation, formats and StringBuilder (chapter 5)
//   v32csharp text.cs -o obj/text.vbin --rom-xml=obj/text.xml && ./Make.sh
#title "text"
using System;
using System.Text;

static class Program
{
    static void Main()
    {
        string name = "Vircon32";
        Console.WriteLine($"{name.Substring(0, 3)} {name[3]} {name.ToUpper()} {name.IndexOf("32")} {name.Length}");
        Console.WriteLine($"same text: {name == "Vircon" + 32}");

        string[] parts = "red,green,blue".Split(',');
        Console.WriteLine(string.Join(" | ", parts));

        Console.WriteLine($"[{42,6}][{-42,-6}]");
        Console.WriteLine($"{255:X4}  {7:D3}  {3.14159f:F2}  {1234567:N0}  {0.25f:P0}");
        Console.WriteLine("{0} + {1}", 1, 2);
        Console.WriteLine($"{int.Parse("-5")}  {float.Parse("2.5") * 2}  {@"C:\games"}");
        bool ok = int.TryParse("12a", out int value);
        Console.WriteLine($"TryParse: {ok} {value}");

        var line = new StringBuilder("HP ");
        line.Append(100).Append('/').Append(100).Insert(0, "> ");
        Console.WriteLine(line.ToString());
        v32.Delete(line);
    }
}
