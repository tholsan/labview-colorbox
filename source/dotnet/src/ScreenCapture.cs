using System;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace ColorPicker
{
    /// <summary>
    /// Lets the user mark a part of the screen with Windows' own screen clip (the same as Win+Shift+S) and takes the picture from the
    /// clipboard. Windows does not tell when the user is done, so Finished() is asked regularly, on the picker thread.
    /// </summary>
    internal sealed class ScreenCapture
    {
        private const int HideTime = 250;           // so that the picker itself is not in the picture
        private const int StartTimeout = 10000;     // for the screen clip to appear
        private const int CopyTimeout = 1000;       // from when it is gone until the picture must be on the clipboard
        private const int Longest = 120000;

        private static string command = "ms-screenclip:";       // the tests replace it

        private bool launched, seen;
        private int started, lastSeen;
        private uint sequence;

        public bool Running { get; private set; }
        public byte[] Picture { get; private set; }     // PNG, or null when the user stopped
        public string Problem { get; private set; }

        public void Start()
        {
            Running = true;
            launched = seen = false;
            Picture = null;
            Problem = null;
            started = Environment.TickCount;
        }

        public void Stop()
        {
            Running = false;
            Picture = null;
        }

        public bool Finished()
        {
            int now = Environment.TickCount, elapsed = unchecked(now - started);
            if (!launched)
            {
                if (elapsed < HideTime) return false;
                launched = true;
                sequence = GetClipboardSequenceNumber();
                try { using (Process.Start(new ProcessStartInfo(command) { UseShellExecute = true })) { } }
                catch (Exception ex) { return End(ex.Message); }
                return false;
            }
            uint latest = GetClipboardSequenceNumber();
            if (latest != sequence)
            {
                sequence = latest;
                Picture = FromClipboard();
                if (Picture != null) return End(null);
            }
            if (IsScreenClip()) { seen = true; lastSeen = now; }
            else if (seen && unchecked(now - lastSeen) > CopyTimeout) return End(null);
            else if (!seen && elapsed > StartTimeout) return End("Windows screen clip did not start.");
            return elapsed > Longest && End(null);
        }

        private bool End(string problem)
        {
            Running = false;
            Problem = problem;
            return true;
        }

        private static bool IsScreenClip()
        {
            int pid;
            Native.GetWindowThreadProcessId(Native.GetForegroundWindow(), out pid);
            try
            {
                using (Process p = Process.GetProcessById(pid))
                    return p.ProcessName == "SnippingTool" || p.ProcessName == "ScreenClippingHost" || p.ProcessName == "ScreenSketch";
            }
            catch (ArgumentException) { return false; }
        }

        private static byte[] FromClipboard()
        {
            try
            {
                IDataObject data = Clipboard.GetDataObject();
                if (data == null) return null;
                var png = data.GetData("PNG") as MemoryStream;
                if (png != null) return png.ToArray();
                using (var image = data.GetData(DataFormats.Bitmap, true) as Image)
                using (var stream = new MemoryStream())
                {
                    if (image == null) return null;
                    image.Save(stream, ImageFormat.Png);
                    return stream.ToArray();
                }
            }
            catch (ExternalException) { return null; }      // another program has the clipboard open
        }

        [DllImport("user32.dll")] private static extern uint GetClipboardSequenceNumber();
    }
}
