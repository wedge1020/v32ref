// where.cs: a program that stops with an exception, to find out where (chapter 16)
//   v32csharp where.cs -g -o obj/where.vbin --rom-xml=obj/where.xml && ./Make.sh

#title "where"

using System;

static class Program
{
    static int[] doors = new int[4];

    static void Open(int door) => doors[door] = 1;

    static void Enter(int room)
    {
        for (int side = 0; side < 4; side++)
            Open(room + side);
    }

    static void Main()
    {
        Enter(0);
        Console.WriteLine("first room");
        Enter(1);
        Console.WriteLine("second room");
    }
}
