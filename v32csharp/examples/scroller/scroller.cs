// scroller.cs: "Starfall", a side-scrolling shooter (chapter 14)
//   v32csharp scroller.cs Art.cs Level.cs Terrain.cs Actors.cs Ship.cs Enemies.cs World.cs Scenes.cs -o obj/scroller.vbin --rom-xml=obj/scroller.xml && ./Make.sh
// D-pad flies the ship, A fires, Start pauses.

#title "Starfall"
#texture Sheet "assets/sheet.png"
#texture Backdrop "assets/backdrop.png"
#sound Theme "assets/theme.wav"
#sound ShootFx "assets/shoot.wav"
#sound BoomFx "assets/boom.wav"
#sound HurtFx "assets/hurt.wav"
#sound ClearFx "assets/clear.wav"

using Vircon32;

static class Program
{
    static void Main()
    {
        Art.DefineRegions();
        var game = new Game();
        game.Run();
    }
}
