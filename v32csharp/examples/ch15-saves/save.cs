// save.cs: a best score kept on the memory card (chapter 15)
//   v32csharp save.cs -o obj/save.vbin --rom-xml=obj/save.xml && ./Make.sh
// A scores a point, B ends the game. Run it with a memory card in the slot.

#title "save"
#saveid "v32cs ch15 save"

using Vircon32;

// What the game keeps, and the file it keeps it in: the best score, the games played, a checksum.
class Records
{
    private const string FileName = "RECORDS1";
    private const int Words = 3;

    public int Best, Games;
    private readonly int[] file = new int[Words];

    // What to tell the player. The records change only when the whole file is good.
    public string Load()
    {
        switch (MemoryCard.State())
        {
            case CardState.None: return "No card: nothing will be kept";
            case CardState.Foreign: return "Another game's card: nothing will be kept";
            case CardState.Blank: return "A new card";
        }
        if (!MemoryCard.Exists(FileName)) return "No records yet";

        int[] data = MemoryCard.Load(FileName);         // a new array, ours to delete
        if (data == null) return Why(MemoryCard.Error());
        bool good = data.Length == Words && data[2] == Checksum(data[0], data[1]);
        if (good)
        {
            Best = data[0];
            Games = data[1];
        }
        v32.Delete(data);
        return good ? "Records loaded" : "The records are damaged: starting again";
    }

    public string Save()
    {
        file[0] = Best;
        file[1] = Games;
        file[2] = Checksum(Best, Games);
        return MemoryCard.Save(FileName, file) ? "Records saved" : Why(MemoryCard.Error());
    }

    private static int Checksum(int best, int games) => ((best * 31 + games) % 65521) ^ 0x5A5A;

    private static string Why(CardError error) => error switch
    {
        CardError.NoCard => "No card: nothing was kept",
        CardError.Foreign => "Another game's card: not written",
        CardError.Full => "The card is full",
        _ => "The card could not be used",
    };
}

static class Program
{
    static void Main()
    {
        var records = new Records();
        string message = records.Load();
        int score = 0;

        while (true)
        {
            if (Gamepad.IsPressed(Button.A)) score++;
            if (Gamepad.IsPressed(Button.B))
            {
                records.Games++;
                if (score > records.Best) records.Best = score;
                score = 0;
                message = records.Save();           // once a game, not once a frame
            }

            Video.ClearScreen(Color.RGB(16, 24, 48));
            Video.Print(100, 80, $"Score   {score}");
            Video.Print(100, 120, $"Best    {records.Best}");
            Video.Print(100, 140, $"Games   {records.Games}");
            Video.Print(100, 200, message);
            Video.Print(100, 280, "A: score    B: end the game");
            Time.EndFrame();
        }
    }
}
