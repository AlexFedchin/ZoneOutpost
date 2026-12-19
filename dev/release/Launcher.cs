// Zone Outpost launcher: the Start menu and desktop shortcuts open this.
// Godot 4.7.2 sometimes crashes while it compiles shaders for the first time
// (heap corruption, 0xC0000374). What it compiled is kept, so this starts the
// game again when that happens, like play.ps1 does in the source tree.
// Built by dev/release/build.ps1 with the C# compiler that comes with Windows.
using System;
using System.Diagnostics;
using System.IO;
using System.Linq;

static class Launcher
{
    [STAThread]
    static int Main(string[] args)
    {
        string dir = AppDomain.CurrentDomain.BaseDirectory;
        string game = Path.Combine(dir, "ZoneOutpost.exe");
        string argLine = string.Join(" ", args.Select(a => a.Contains(" ") ? "\"" + a + "\"" : a));
        for (int i = 0; i < 5; i++)
        {
            var p = Process.Start(new ProcessStartInfo(game, argLine) { WorkingDirectory = dir, UseShellExecute = false });
            if (!p.WaitForExit(45000)) return 0;                  // it's running: the crash comes early
            if (p.ExitCode != unchecked((int)0xC0000374)) return p.ExitCode;
        }
        return 1;
    }
}
