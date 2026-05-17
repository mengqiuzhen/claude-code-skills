using System;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

class SendKeysHelper
{
    [DllImport("user32.dll")]
    static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    static extern bool AllowSetForegroundWindow(uint dwProcessId);

    [DllImport("user32.dll")]
    static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("user32.dll")]
    static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

    [DllImport("kernel32.dll")]
    static extern uint GetCurrentThreadId();

    [DllImport("user32.dll")]
    static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    static extern bool IsIconic(IntPtr hWnd);

    static string EscapeJson(string s)
    {
        return s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\n", "\\n").Replace("\r", "\\r");
    }

    [STAThread]
    static int Main(string[] args)
    {
        long rawHandle = 0;
        string text = null;
        bool doSend = false;

        foreach (string arg in args)
        {
            if (arg.StartsWith("/handle:") && arg.Length > 8)
                long.TryParse(arg.Substring(8), out rawHandle);
            else if (arg.StartsWith("/text:") && arg.Length > 6)
                text = arg.Substring(6);
            else if (arg == "/send")
                doSend = true;
        }

        if (rawHandle == 0)
        {
            Console.Write("{\"success\":false,\"error\":\"Missing or invalid /handle\"}");
            return 1;
        }
        if (string.IsNullOrEmpty(text))
        {
            Console.Write("{\"success\":false,\"error\":\"Missing /text\"}");
            return 1;
        }

        IntPtr hWnd = new IntPtr(rawHandle);

        // Restore window if minimized
        if (IsIconic(hWnd))
            ShowWindow(hWnd, 9); // SW_RESTORE

        // Focus using AttachThreadInput for reliability
        uint pid = 0;
        uint targetThreadId = GetWindowThreadProcessId(hWnd, out pid);
        uint currentThreadId = GetCurrentThreadId();

        AttachThreadInput(currentThreadId, targetThreadId, true);
        SetForegroundWindow(hWnd);
        Thread.Sleep(100);
        AttachThreadInput(currentThreadId, targetThreadId, false);

        // Verify focus
        Thread.Sleep(200);
        IntPtr foreground = GetForegroundWindow();

        if (foreground != hWnd)
        {
            // Retry with AllowSetForegroundWindow
            AllowSetForegroundWindow(pid);
            AttachThreadInput(currentThreadId, targetThreadId, true);
            SetForegroundWindow(hWnd);
            Thread.Sleep(100);
            AttachThreadInput(currentThreadId, targetThreadId, false);
            Thread.Sleep(200);
            foreground = GetForegroundWindow();
        }

        if (foreground != hWnd)
        {
            Console.Write("{\"success\":false,\"error\":\"Could not focus. Try clicking VSCode first.\"}");
            return 1;
        }

        // Use clipboard for Chinese/Unicode support
        try
        {
            Clipboard.SetText(text, TextDataFormat.UnicodeText);
        }
        catch (Exception ex)
        {
            Console.Write("{\"success\":false,\"error\":\"Clipboard failed: " + EscapeJson(ex.Message) + "\"}");
            return 1;
        }

        Thread.Sleep(100);

        // Paste
        SendKeys.SendWait("^(v)");
        Thread.Sleep(300);

        // Send Enter if requested
        if (doSend)
        {
            Thread.Sleep(300);
            SendKeys.SendWait("{ENTER}");
        }

        Console.Write("{\"success\":true,\"method\":\"clipboard\"}");
        return 0;
    }
}
