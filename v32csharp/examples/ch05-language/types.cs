// types.cs: the sizes and ranges of the number types (chapter 5)
//   v32csharp types.cs -o obj/types.vbin --rom-xml=obj/types.xml && ./Make.sh
#title "types"
using System;

static class Program
{
    static void Main()
    {
        int big = int.MaxValue;
        big++;
        Console.WriteLine($"int.MaxValue + 1 = {big}");
        byte wrapped = (byte)300;
        Console.WriteLine($"(byte)300 = {wrapped}    (short)40000 = {(short)40000}");
        long coins = 3000000000L * 3;
        Console.WriteLine($"long: {coins}");
        Console.WriteLine($"sizeof: char {sizeof(char)}, int {sizeof(int)}, long {sizeof(long)}, double {sizeof(double)}");

        Console.WriteLine($"1.0 / 3 = {1.0 / 3}");
        Console.WriteLine($"0.1 + 0.2 = {0.1 + 0.2}");
        Console.WriteLine($"16777217.0 = {16777217.0}");
        Console.WriteLine($"7 / 2 = {7 / 2}    -7 / 2 = {-7 / 2}    -7 % 3 = {-7 % 3}    7f / 2 = {7f / 2}");
        Console.WriteLine($"(int)-2.7f = {(int)-2.7f}    Math.Round(2.5f) = {Math.Round(2.5f)}");
        Console.WriteLine($"Math.Sqrt(-1) = {Math.Sqrt(-1)}");

        int zero = 0;
        Console.WriteLine(10 / zero);
    }
}
