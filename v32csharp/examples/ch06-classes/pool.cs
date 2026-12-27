// pool.cs: a generic pool: sparks that are reused, never allocated while running (chapter 6)
//   v32csharp pool.cs -o obj/pool.vbin --rom-xml=obj/pool.xml && ./Make.sh
#title "pool"
using System;
using Vircon32;

interface IPoolable
{
    bool Alive { get; set; }
}

class Pool<T> where T : class, IPoolable, new()
{
    readonly T[] items;
    public int Used { get; private set; }

    public Pool(int size)
    {
        items = new T[size];
        for (int i = 0; i < size; i++) items[i] = new T();
    }

    public int Size => items.Length;
    public T this[int i] => items[i];

    public T Take()
    {
        foreach (T item in items)
            if (!item.Alive)
            {
                item.Alive = true;
                Used++;
                return item;
            }
        return null;
    }

    public void Return(T item)
    {
        item.Alive = false;
        Used--;
    }
}

class Spark : IPoolable
{
    public bool Alive { get; set; }
    public float X, Y, Dx, Dy;
    public int Color;
}

static class Program
{
    static void Main()
    {
        var sparks = new Pool<Spark>(120);
        var random = new Random(7);
        int[] colors = { Color.Yellow, Color.Orange, Color.Red, Color.White };
        int baseline = 0, frame = 0;

        while (true)
        {
            for (int i = 0; i < 2; i++)
            {
                Spark s = sparks.Take();
                if (s == null) break;
                s.X = 320;
                s.Y = 300;
                s.Dx = random.Next(-40, 41) / 10.0f;
                s.Dy = -random.Next(40, 90) / 10.0f;
                s.Color = colors[random.Next(colors.Length)];
            }

            Video.ClearScreen(Color.RGB(10, 12, 30));
            for (int i = 0; i < sparks.Size; i++)
            {
                Spark s = sparks[i];
                if (!s.Alive) continue;
                s.X += s.Dx;
                s.Y += s.Dy;
                s.Dy += 0.15f;
                if (s.Y > 360) sparks.Return(s);
                else Video.FillRect((int)s.X, (int)s.Y, 6, 6, s.Color);
            }
            Video.Print(16, 12, $"sparks in use: {sparks.Used} of {sparks.Size}");
            int heap = v32.HeapUsed();
            if (++frame == 2) baseline = heap;
            Video.Print(16, 34, $"heap words since frame 2: {(frame > 2 ? heap - baseline : 0)}");
            Time.EndFrame();
        }
    }
}
