// exceptions.cs: try, catch, finally, throw and using (chapter 15)
//   v32csharp exceptions.cs --exceptions --alloc=gc -o obj/exceptions.vbin --rom-xml=obj/exceptions.xml && ./Make.sh

#title "exceptions"

using System;

class LevelException : Exception
{
    public readonly int Line;

    public LevelException(int line, string message) : base(message) => Line = line;
}

class Loading : IDisposable
{
    public Loading() => Console.WriteLine("  [loading");
    public void Dispose() => Console.WriteLine("   done]");
}

static class Program
{
    // Each line of a level is "kind,count": "drone,4".
    static int Count(string[] level)
    {
        using var loading = new Loading();
        int total = 0;
        for (int i = 0; i < level.Length; i++)
        {
            string[] parts = level[i].Split(',');
            if (parts[0] != "drone" && parts[0] != "tank")
                throw new LevelException(i + 1, $"unknown enemy '{parts[0]}'");
            total += int.Parse(parts[1]);
        }
        return total;
    }

    static void Try(string name, string[] level)
    {
        Console.WriteLine(name);
        try
        {
            Console.WriteLine($"  {Count(level)} enemies");
        }
        catch (LevelException e)
        {
            Console.WriteLine($"  line {e.Line}: {e.Message}");
        }
        catch (FormatException e)
        {
            Console.WriteLine($"  {e.Message}");
        }
        catch (IndexOutOfRangeException)
        {
            Console.WriteLine("  a line without a comma");
        }
        finally
        {
            Console.WriteLine($"  end of {name}");
        }
    }

    static void Main()
    {
        Try("good", new[] { "drone,4", "tank,2" });
        Try("typo", new[] { "drnoe,4" });
        Try("late typo", new[] { "drone,4", "tnak,1" });
        Try("number", new[] { "drone,four" });
        Try("comma", new[] { "tank" });

        try
        {
            try
            {
                Count(new[] { "boss,1" });
            }
            catch (Exception e)
            {
                Console.WriteLine($"logged: {e.GetType().Name}");
                throw;                              // pass it on, as it is
            }
        }
        catch (LevelException e) when (e.Line == 1)
        {
            Console.WriteLine($"caught again: line {e.Line}");
        }

        throw new LevelException(0, "nobody catches this one");
    }
}
