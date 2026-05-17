using System;
using System.Runtime.InteropServices;
using System.Text;

class WindowFinder
{
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern int GetWindowTextW(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    static extern int GetWindowTextLengthW(IntPtr hWnd);

    [DllImport("user32.dll")]
    static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll")]
    static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    static string EscapeJson(string s)
    {
        return s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\n", "\\n").Replace("\r", "\\r").Replace("\t", "\\t");
    }

    static int Main(string[] args)
    {
        string pattern = "Visual Studio Code";
        string filter = null;

        for (int i = 0; i < args.Length; i++)
        {
            if (args[i].StartsWith("/pattern:") && args[i].Length > 9)
                pattern = args[i].Substring(9);
            else if (args[i].StartsWith("/filter:") && args[i].Length > 8)
                filter = args[i].Substring(8);
        }

        IntPtr bestHandle = IntPtr.Zero;
        string bestTitle = "";
        uint bestPid = 0;

        EnumWindows(delegate(IntPtr hWnd, IntPtr lParam)
        {
            if (!IsWindowVisible(hWnd))
                return true;

            int textLen = GetWindowTextLengthW(hWnd) + 1;
            if (textLen <= 1)
                return true;

            var sb = new StringBuilder(textLen);
            GetWindowTextW(hWnd, sb, textLen);
            string title = sb.ToString();

            if (title.IndexOf(pattern, StringComparison.OrdinalIgnoreCase) < 0)
                return true;

            // If filter is specified, prefer windows matching it
            if (filter != null)
            {
                if (title.IndexOf(filter, StringComparison.OrdinalIgnoreCase) >= 0)
                {
                    // Exact match on filter is best
                    bestHandle = hWnd;
                    bestTitle = title;
                    GetWindowThreadProcessId(hWnd, out bestPid);
                    return false; // stop search
                }
                // Otherwise keep looking but don't overwrite if we already have a match
                if (bestHandle != IntPtr.Zero)
                    return true;
            }

            // First match
            bestHandle = hWnd;
            bestTitle = title;
            GetWindowThreadProcessId(hWnd, out bestPid);
            return true;
        }, IntPtr.Zero);

        if (bestHandle != IntPtr.Zero)
        {
            Console.Write("{");
            Console.Write("\"found\":true,");
            Console.Write("\"handle\":" + bestHandle.ToInt64() + ",");
            Console.Write("\"pid\":" + bestPid + ",");
            Console.Write("\"title\":\"" + EscapeJson(bestTitle) + "\"");
            Console.Write("}");
        }
        else
        {
            Console.Write("{\"found\":false}");
        }
        return 0;
    }
}
