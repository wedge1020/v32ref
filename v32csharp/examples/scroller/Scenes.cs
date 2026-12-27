// Scenes.cs: the title, the level and the end screen, and the loop that runs one of them.
using Vircon32;

interface IScene
{
    void Enter();                   // it has just become the current scene
    IScene Update();                // one step; returns the scene that takes over, or null to stay
    void Draw();
    void Leave();
}

class Game
{
    public readonly TitleScene Title;
    public readonly PlayScene Play;
    public readonly EndScene End;
    public int Frame;               // frames since the game started

    public Game()
    {
        Title = new TitleScene(this);
        Play = new PlayScene(this);
        End = new EndScene(this);
    }

    public void Run()
    {
        IScene current = Title;
        current.Enter();
        IScene next = null;
        while (true)
        {
            if (next != null)
            {
                current.Leave();
                current = next;
                current.Enter();
            }
            next = current.Update();
            Video.ClearScreen(Color.Black);
            current.Draw();
            Time.EndFrame();
            Frame++;
        }
    }
}

class TitleScene : IScene
{
    private readonly Game game;
    private readonly Camera camera = new Camera { Speed = 1 };

    public TitleScene(Game game) => this.game = game;

    public void Enter() => camera.X = 0;
    public void Leave() { }

    public IScene Update()
    {
        camera.Update();
        if (!Gamepad.IsPressed(Button.Start) && !Gamepad.IsPressed(Button.A)) return null;
        game.Play.Prepare(0, 0, 3);
        return game.Play;
    }

    public void Draw()
    {
        Parallax.Backdrops(camera);
        Text.Centered(110, "STARFALL", Color.Yellow, 4);
        Text.Centered(200, "D-PAD: FLY    A: FIRE    START: PAUSE", Color.White, 1);
        if (game.Frame / 30 % 2 == 0) Text.Centered(260, "PRESS START", Color.White, 1);
    }
}

class PlayScene : IScene
{
    private readonly Game game;
    private readonly World world = new World();
    private int level, score, lives;
    private bool paused;

    public PlayScene(Game game) => this.game = game;

    // What the next Enter() starts. The world itself is not touched before that: the frame in
    // which a level ends still draws it.
    public void Prepare(int level, int score, int lives)
    {
        this.level = level;
        this.score = score;
        this.lives = lives;
    }

    public void Enter()
    {
        world.Start(level, score, lives);
        paused = false;
        Sfx.StartMusic();
    }

    public void Leave() => Sfx.StopMusic();

    public IScene Update()
    {
        if (Gamepad.IsPressed(Button.Start))
        {
            paused = !paused;
            if (paused) Sfx.PauseMusic();
            else Sfx.ResumeMusic();
        }
        if (paused) return null;
        world.Update();
        if (world.Cleared && world.Number + 1 < Level.All.Length)
        {
            Prepare(world.Number + 1, world.Score, world.Lives);
            return this;                        // leave and enter again, with the next level
        }
        if (world.Cleared || world.Lost)
        {
            game.End.Prepare(world.Cleared, world.Score);
            return game.End;
        }
        return null;
    }

    public void Draw() => world.Draw();
}

class EndScene : IScene
{
    private readonly Game game;
    private bool won;
    private int score;

    public EndScene(Game game) => this.game = game;

    public void Prepare(bool won, int score)
    {
        this.won = won;
        this.score = score;
    }

    public void Enter() { }
    public void Leave() { }

    public IScene Update() => Gamepad.IsPressed(Button.Start) ? game.Title : null;

    public void Draw()
    {
        Text.Centered(110, won ? "YOU WIN" : "GAME OVER", Color.Yellow, 3);
        Text.Centered(190, "SCORE", Color.White, 1);
        Video.Print(290, 215, $"{score:D6}");
        Text.Centered(280, "PRESS START", Color.White, 1);
    }
}
