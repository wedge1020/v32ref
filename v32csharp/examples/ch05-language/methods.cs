// methods.cs: parameters, arrays and the preprocessor (chapter 5)
//   v32csharp methods.cs -o obj/methods.vbin --rom-xml=obj/methods.xml && ./Make.sh
#title "methods"
#define CHEATS
using System;

static class Extra
{
    public static void Swap(ref int a, ref int b)
    {
        int t = a;
        a = b;
        b = t;
    }

    public static void Divide(int a, int b, out int quotient, out int rest)
    {
        quotient = a / b;
        rest = a % b;
    }

    public static int Sum(params int[] values)
    {
        int total = 0;
        foreach (int v in values) total += v;
        return total;
    }

    public static int Damage(int power, int armor = 2, int bonus = 0) => power - armor + bonus;
}

static class Program
{
    const int Columns = 4, Rows = 3;

    static void Main()
    {
        int x = 1, y = 2;
        Extra.Swap(ref x, ref y);
        Extra.Divide(17, 5, out int q, out var r);
        Console.WriteLine($"swap {x} {y}   17 / 5 = {q} rest {r}");
        Console.WriteLine($"sum {Extra.Sum(1, 2, 3)} {Extra.Sum()}   damage {Extra.Damage(10)} {Extra.Damage(10, bonus: 5)}");

        var grid = new int[Rows, Columns];
        for (int row = 0; row < grid.GetLength(0); row++)
            for (int col = 0; col < grid.GetLength(1); col++)
                grid[row, col] = row * 10 + col;
        Console.WriteLine($"{grid.Length} cells, rank {grid.Rank}, last {grid[Rows - 1, grid.GetUpperBound(1)]}");

        int[,] small = { { 1, 2 }, { 3, 4 } };
        int[][] ragged = new int[2][];
        ragged[0] = new int[] { 5, 6, 7 };
        Console.WriteLine($"{small[1, 0]}  {ragged[0].Length}  {ragged[1] == null}");

        int[] times = { 52, 17, 80, 33 };
        Array.Sort(times);
        Console.WriteLine(string.Join(" ", times));

#if CHEATS && V32CSHARP
        Console.WriteLine("built with cheats, by v32csharp");
#endif
#if V32CSHARP_MALLOC
        Console.WriteLine("memory: malloc");
#elif V32CSHARP_GC
        Console.WriteLine("memory: gc");
#endif
        Console.WriteLine($"past the end: {times[times.Length]}");
    }
}
