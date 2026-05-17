using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Automation;

class UIAReader
{
    [DllImport("user32.dll")]
    static extern bool SetForegroundWindow(IntPtr hWnd);

    static string EscapeJson(string s)
    {
        if (s == null) return "";
        return s.Replace("\\", "\\\\").Replace("\"", "\\\"").Replace("\n", "\\n").Replace("\r", "\\r").Replace("\t", "\\t");
    }

    static List<string> texts;
    static int maxTexts;

    static void Walk(AutomationElement el, int depth)
    {
        if (depth > 10) return;
        if (texts.Count >= maxTexts) return;

        try
        {
            string name = (el.Current.Name ?? "").Trim();
            string className = el.Current.ClassName ?? "";

            // Try to get value via ValuePattern
            string val = "";
            try
            {
                object vp = el.GetCurrentPropertyValue(ValuePattern.ValueProperty, true);
                if (vp != null && vp != AutomationElement.NotSupported)
                    val = (vp.ToString() ?? "").Trim();
            }
            catch { }

            // Collect meaningful text
            if (!string.IsNullOrWhiteSpace(val) && val.Length > 5)
                texts.Add(val);

            if (!string.IsNullOrWhiteSpace(name) && name.Length > 10 && !name.Contains("uid="))
                texts.Add("[name] " + name);

            foreach (AutomationElement child in el.FindAll(TreeScope.Children, Condition.TrueCondition))
            {
                Walk(child, depth + 1);
            }
        }
        catch { }
    }

    static int Main(string[] args)
    {
        long rawHandle = 0;
        int limit = 50;

        foreach (string arg in args)
        {
            if (arg.StartsWith("/handle:") && arg.Length > 8)
                long.TryParse(arg.Substring(8), out rawHandle);
            else if (arg.StartsWith("/limit:") && arg.Length > 7)
                int.TryParse(arg.Substring(7), out limit);
        }

        if (rawHandle == 0)
        {
            Console.Write("{\"success\":false,\"error\":\"Missing /handle\"}");
            return 1;
        }

        IntPtr hWnd = new IntPtr(rawHandle);

        try
        {
            AutomationElement root = AutomationElement.FromHandle(hWnd);
            texts = new List<string>();
            maxTexts = limit;

            Walk(root, 0);

            var sb = new StringBuilder();
            sb.Append("{\"success\":true,\"texts\":[");
            for (int i = 0; i < texts.Count; i++)
            {
                if (i > 0) sb.Append(",");
                sb.Append("\"" + EscapeJson(texts[i]) + "\"");
            }
            sb.Append("],\"count\":" + texts.Count + "}");
            Console.Write(sb.ToString());
        }
        catch (Exception ex)
        {
            Console.Write("{\"success\":false,\"error\":\"" + EscapeJson(ex.Message) + "\"}");
            return 1;
        }
        return 0;
    }
}
