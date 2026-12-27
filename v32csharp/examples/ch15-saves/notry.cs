// v32ref: expect-fail
// notry.cs: try and catch without --exceptions do not translate (chapter 15)
//   v32csharp notry.cs -o obj/notry.vbin --rom-xml=obj/notry.xml

#title "notry"

using System;

static class Program
{
    static void Main()
    {
        try
        {
            Console.WriteLine(int.Parse("12x"));
        }
        catch (FormatException)
        {
            Console.WriteLine("not a number");
        }
    }
}
