using System;
using System.Diagnostics;
using System.IO;

class ClaudeWrapper
{
    [STAThread]
    static int Main()
    {
        string myDir = Path.GetDirectoryName(System.Reflection.Assembly.GetExecutingAssembly().Location);
        string realExe = Path.Combine(myDir, "claude-real.exe");

        if (!File.Exists(realExe))
        {
            Console.Error.WriteLine("ERROR: claude-real.exe not found");
            return 1;
        }

        // Get raw command line without our own exe path
        string rawCmdLine = Environment.CommandLine;

        // Strip our own exe name (first token, possibly quoted)
        rawCmdLine = StripFirstArg(rawCmdLine);

        // Append --replay-user-messages if not already there
        if (!rawCmdLine.Contains("--replay-user-messages"))
        {
            if (rawCmdLine.Length > 0)
                rawCmdLine += " ";
            rawCmdLine += "--replay-user-messages";
        }

        var psi = new ProcessStartInfo
        {
            FileName = realExe,
            Arguments = rawCmdLine,
            UseShellExecute = false
        };

        var proc = Process.Start(psi);
        if (proc == null) return 1;

        proc.WaitForExit();
        return proc.ExitCode;
    }

    static string StripFirstArg(string cmdLine)
    {
        // Environment.CommandLine starts with "exe path" or possibly with the shell wrapping
        // e.g.: "C:\path\to\claude.exe" --arg1 --arg2
        // or: C:\path\to\claude.exe --arg1 --arg2
        if (cmdLine.Length == 0) return "";

        int i;
        if (cmdLine[0] == '"')
        {
            i = 1;
            while (i < cmdLine.Length && cmdLine[i] != '"') i++;
            i++; // skip closing quote
        }
        else
        {
            i = 0;
            while (i < cmdLine.Length && cmdLine[i] != ' ' && cmdLine[i] != '\t') i++;
        }

        // Skip whitespace between first arg and rest
        while (i < cmdLine.Length && (cmdLine[i] == ' ' || cmdLine[i] == '\t')) i++;

        return cmdLine.Substring(i);
    }
}
