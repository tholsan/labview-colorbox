using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace ColorPicker
{
    /// <summary>
    /// The window and its browser. Everything here runs on the picker thread. No async/await: its
    /// generated types would make Assembly.GetTypes() need WebView2 before AssemblyResolve is in place.
    /// </summary>
    internal sealed class PickerWindow : Form
    {
        private const string Origin = "https://picker.example/";
        private const int PollTimeout = 5000;
        private const int StartTimeout = 20000;

        private static bool loaderSet;
        private readonly Timer watch = new Timer { Interval = 100 };        // runs while a picker is open
        private readonly Timer idle = new Timer { Interval = Engine.IdleMilliseconds };     // runs while none is
        private WebView2 web;
        private bool pageLoaded, quitting;
        private bool active;                        // from Open until accept, cancel, error or Close
        private PickerOptions options;              // the latest request
        private IntPtr previous;                    // the window that was in front before the picker
        private bool wasInFront;                    // the picker, and not another program, had the user's attention last
        private readonly ScreenCapture capture = new ScreenCapture();
        private byte[] picture;                     // the latest capture, until the page has fetched it
        private Size cssSize = new Size(320, 480);
        private uint dpi = 96;

        public static void RunMessageLoop(Action<PickerWindow> started)
        {
            // Before any window exists on this thread, so that they all become DPI-aware even if the host is not.
            try { Native.SetThreadDpiAwarenessContext(new IntPtr(-4)); }
            catch (EntryPointNotFoundException) { }
            Application.SetUnhandledExceptionMode(UnhandledExceptionMode.CatchException, true);

            using (var w = new PickerWindow())
            {
                Application.ThreadException += (s, e) => w.Fail("Color picker error: " + e.Exception.Message);
                IntPtr force = w.Handle;            // BeginInvoke needs it; the window stays hidden
                started(w);
                Application.Run();
            }
        }

        private PickerWindow()
        {
            AutoScaleMode = AutoScaleMode.None;
            FormBorderStyle = FormBorderStyle.FixedDialog;
            MaximizeBox = MinimizeBox = ShowInTaskbar = ShowIcon = false;
            StartPosition = FormStartPosition.Manual;
            watch.Tick += (s, e) => Watch();
            idle.Tick += (s, e) => { if (Engine.Retire()) Shutdown(); };
        }

        public void Post(Action action)
        {
            try { BeginInvoke(action); }
            catch (InvalidOperationException) { }   // already shut down
        }

        // ---- Requests from LabVIEW ----

        public void Open(PickerOptions o)
        {
            if (active && options.Owner != o.Owner) Cancel("replaced");
            options = o;
            active = true;
            capture.Stop();
            idle.Stop();
            watch.Start();
            Text = o.Title;
            try
            {
                if (web == null) StartBrowser();
                else if (pageLoaded) SendOptions();
            }
            catch (WebView2RuntimeNotFoundException)
            {
                Fail("Microsoft Edge WebView2 Runtime is not installed on this computer.");
            }
            catch (Exception ex) { Fail("The color picker could not start: " + ex.Message); }
        }

        /// <summary>Everything Open does the first time, except showing the window.</summary>
        public void Preload()
        {
            idle.Stop();
            if (web != null) return;
            try { StartBrowser(); }
            catch (Exception) { DropBrowser(); return; }        // the next Open tries again and reports it
            PickerOptions.Parse("{\"color\":\"#000000\",\"x\":0,\"y\":0}");       // compiles that code too
        }

        public void CloseFor(Session owner)
        {
            if (active && options.Owner == owner) End();
        }

        private void End()
        {
            active = false;
            capture.Stop();
            picture = null;
            watch.Stop();
            if (!Engine.KeepReady) idle.Start();
            bool front = Visible && Native.GetForegroundWindow() == Handle;
            Hide();
            if (front && previous != IntPtr.Zero) Native.SetForegroundWindow(previous);     // else Windows chooses
        }

        public void Shutdown()
        {
            quitting = true;
            watch.Dispose();
            idle.Dispose();
            Hide();
            DropBrowser();
            Application.ExitThread();
        }

        // ---- Browser ----

        private void StartBrowser()
        {
            UseOurLoader();
            CoreWebView2Environment.GetAvailableBrowserVersionString();     // throws if the runtime is missing

            pageLoaded = false;
            var w = new WebView2 { Dock = DockStyle.Fill, AllowExternalDrop = false };
            w.CreationProperties = new CoreWebView2CreationProperties { UserDataFolder = Files.UserDataFolder() };
            w.CoreWebView2InitializationCompleted += (s, e) =>
            {
                if (w != web) return;
                if (!e.IsSuccess) { DropBrowser(); Fail("WebView2 could not start: " + e.InitializationException.Message); return; }
                Configure(w.CoreWebView2);
            };
            web = w;
            Controls.Add(w);
            IntPtr force = w.Handle;
            w.EnsureCoreWebView2Async(null);        // the result arrives in the event above
        }

        // WebView2 accepts the loader folder only once per process, and only before anything else is called.
        private static void UseOurLoader()
        {
            lock (typeof(PickerWindow))
            {
                if (loaderSet) return;
                try { CoreWebView2Environment.SetLoaderDllFolderPath(Files.LoaderFolder()); }
                catch (InvalidOperationException) { }   // other code in this process already uses WebView2 and its loader
                loaderSet = true;
            }
        }

        private void Configure(CoreWebView2 core)
        {
            core.Settings.AreDevToolsEnabled = false;
            core.Settings.AreDefaultContextMenusEnabled = false;
            core.Settings.AreBrowserAcceleratorKeysEnabled = false;
            core.Settings.IsStatusBarEnabled = false;
            core.Settings.IsZoomControlEnabled = false;
            // The page is answered from memory. https makes it a secure context, which the eyedropper needs.
            core.AddWebResourceRequestedFilter(Origin + "*", CoreWebView2WebResourceContext.All);
            core.WebResourceRequested += (s, e) =>
            {
                if (e.Request.Uri == Origin + "picker.html")
                    e.Response = core.Environment.CreateWebResourceResponse(Files.Page(), 200, "OK", "Content-Type: text/html; charset=utf-8");
                else if (e.Request.Uri == Origin + "capture.png" && picture != null)
                    e.Response = core.Environment.CreateWebResourceResponse(new MemoryStream(picture), 200, "OK", "Content-Type: image/png\r\nCache-Control: no-store");
                else e.Response = core.Environment.CreateWebResourceResponse(null, 404, "Not Found", "");
            };
            core.NavigationStarting += (s, e) => e.Cancel = !e.Uri.StartsWith(Origin, StringComparison.Ordinal);
            core.FrameNavigationStarting += (s, e) => e.Cancel = true;
            core.NewWindowRequested += (s, e) => e.Handled = true;
            // A navigation blocked above also completes without success, but then the page is already loaded.
            core.NavigationCompleted += (s, e) => { if (!e.IsSuccess && !pageLoaded) { DropBrowser(); Fail("The color picker's page could not be loaded: " + e.WebErrorStatus); } };
            core.WebMessageReceived += (s, e) => FromPage(e.WebMessageAsJson);
            core.ProcessFailed += (s, e) =>
            {
                string kind = e.ProcessFailedKind.ToString();
                if (kind != "BrowserProcessExited" && kind != "RenderProcessExited") return;
                Post(() => { DropBrowser(); Fail("The browser process stopped: " + kind); });
            };
            core.Navigate(Origin + "picker.html");
        }

        private void DropBrowser()
        {
            if (web == null) return;
            WebView2 old = web;
            web = null;
            pageLoaded = false;
            Controls.Remove(old);
            old.Dispose();
        }

        private void Fail(string text)
        {
            if (!active) return;
            End();
            options.Owner.Messages.Error(text);
        }

        // ---- Messages to and from the page ----

        private void SendOptions()
        {
            var message = new Dictionary<string, object> { { "session", options.Id }, { "options", options.Values } };
            web.CoreWebView2.PostWebMessageAsJson(Json.Write(message));
        }

        private void FromPage(string json)
        {
            Dictionary<string, object> m = Json.ReadObject(json);
            string type = (string)m["type"];
            if (type == "loaded") { pageLoaded = true; if (active) SendOptions(); return; }

            if (type == "size") { cssSize = SizeOf(m); if (Visible) FitToScreen(Location); return; }
            if (!active || Convert.ToInt32(m["session"]) != options.Id) return;     // left over from an earlier Open
            m.Remove("session");
            if (type == "capture") { if (!capture.Running) { capture.Start(); Hide(); } return; }
            if (type == "captured") { picture = null; return; }
            if (type == "applied")
            {
                cssSize = SizeOf(m);
                ShowWindow();
                m = new Dictionary<string, object> { { "type", "ready" }, { "ms", unchecked(Environment.TickCount - options.OpenedAt) } };
            }
            bool final = type == "accept" || type == "cancel";
            if (final) End();
            options.Owner.Messages.Add(options.Id, m, final);
        }

        private static Size SizeOf(Dictionary<string, object> m)
        {
            return new Size(Convert.ToInt32(m["width"]), Convert.ToInt32(m["height"]));
        }

        private void Cancel(string reason)
        {
            if (!active) return;
            End();
            options.Owner.Messages.Add(options.Id, new Dictionary<string, object> { { "type", "cancel" }, { "reason", reason } }, true);
        }

        // ---- Window ----

        private void ShowWindow()
        {
            Point at = Cursor.Position;
            if (options.HasPosition)
            {
                Rectangle m = Native.MonitorBounds(options.Monitor);        // in real pixels, on this thread
                at = new Point(m.X + (int)(options.FractionX * m.Width), m.Y + (int)(options.FractionY * m.Height));
            }
            Location = at;                          // first, so that the window gets that monitor's DPI
            dpi = Native.WindowDpi(Handle);
            FitToScreen(at);
            IntPtr front = Native.GetForegroundWindow();
            if (front != Handle) previous = front;
            BringUp();
        }

        private void BringUp()
        {
            TopMost = true;
            wasInFront = false;
            Show();
            Activate();
            web.Focus();
        }

        private void CaptureDone()
        {
            picture = capture.Picture;
            BringUp();
            var message = new Dictionary<string, object> { { "session", options.Id }, { "capture", picture != null ? "picture" : capture.Problem == null ? "none" : "failed" }, { "text", capture.Problem } };
            web.CoreWebView2.PostWebMessageAsJson(Json.Write(message));
        }

        private void FitToScreen(Point at)
        {
            ClientSize = new Size((int)Math.Ceiling(cssSize.Width * dpi / 96.0), (int)Math.Ceiling(cssSize.Height * dpi / 96.0));
            Rectangle area = Screen.FromPoint(at).WorkingArea;
            Location = new Point(Math.Max(area.Left, Math.Min(at.X, area.Right - Width)),
                                 Math.Max(area.Top, Math.Min(at.Y, area.Bottom - Height)));
        }

        private void Watch()
        {
            if (options.Owner.MillisecondsSincePoll > PollTimeout) { Cancel("no-poll"); return; }
            if (capture.Running)
            {
                if (capture.Finished()) CaptureDone();
                return;
            }
            if (!Visible)
            {
                if (unchecked(Environment.TickCount - options.OpenedAt) < StartTimeout) return;
                DropBrowser();
                Fail("The color picker's browser did not start within " + StartTimeout / 1000 + " s.");
                return;
            }

            CheckFront();
        }

        /// <summary>
        /// Follows which window the user works in. Another window of this program: a click outside, which cancels as in LabVIEW's
        /// own popup. Another program: the picker stays, but not on top, and gets the focus back when the user returns.
        /// (An owner window on LabVIEW's thread would keep us on top too, but would tie the two threads' input together: if LabVIEW hangs, so do we.)
        /// </summary>
        private void CheckFront()
        {
            if (!active || !Visible) return;
            IntPtr front = Native.GetForegroundWindow();
            int pid;
            Native.GetWindowThreadProcessId(front, out pid);
            if (pid == 0) return;
            if (front == Handle) { wasInFront = true; if (!TopMost) TopMost = true; return; }
            if (pid == Process.GetCurrentProcess().Id)
            {
                if (wasInFront) { Cancel("outside"); return; }
                TopMost = true;
                Native.SetForegroundWindow(Handle);
                return;
            }
            wasInFront = false;
            if (IsOurBrowser(pid) || !TopMost) return;      // the eyedropper's own window
            TopMost = false;
            Native.SetWindowPos(Handle, front, 0, 0, 0, 0, 0x13);       // behind it; no move, size or activate
        }

        protected override void OnActivated(EventArgs e)
        {
            wasInFront = true;
            base.OnActivated(e);
        }

        protected override void OnDeactivate(EventArgs e)
        {
            base.OnDeactivate(e);
            Post(CheckFront);           // at once instead of at the next Watch; the new window is not in front until now
        }

        private static bool IsOurBrowser(int pid)
        {
            try { using (Process p = Process.GetProcessById(pid)) return p.ProcessName == "msedgewebview2"; }
            catch (ArgumentException) { return false; }
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            // Any close but our own only hides the window, whichever way it came (X, Alt+F4, WM_CLOSE).
            if (!quitting && e.CloseReason != CloseReason.WindowsShutDown) { e.Cancel = true; Cancel("closed"); }
            base.OnFormClosing(e);
        }

        protected override void WndProc(ref Message m)
        {
            base.WndProc(ref m);
            if (m.Msg == 0x02E0)                    // WM_DPICHANGED: moved to a monitor with another scaling
            {
                dpi = (uint)(m.WParam.ToInt64() & 0xFFFF);
                var r = (Native.Rect)Marshal.PtrToStructure(m.LParam, typeof(Native.Rect));
                Location = new Point(r.Left, r.Top);
                ClientSize = new Size((int)Math.Ceiling(cssSize.Width * dpi / 96.0), (int)Math.Ceiling(cssSize.Height * dpi / 96.0));
            }
        }
    }

    internal static class Native
    {
        [StructLayout(LayoutKind.Sequential)]
        public struct Rect { public int Left, Top, Right, Bottom; }

        [StructLayout(LayoutKind.Sequential)]
        private struct MonitorInfo { public int Size; public Rect Monitor, Work; public int Flags; }

        [DllImport("user32.dll")] public static extern IntPtr SetThreadDpiAwarenessContext(IntPtr context);
        [DllImport("user32.dll")] private static extern uint GetDpiForWindow(IntPtr window);
        [DllImport("user32.dll")] public static extern IntPtr MonitorFromPoint(Point p, uint flags);
        [DllImport("user32.dll")] private static extern bool GetMonitorInfo(IntPtr monitor, ref MonitorInfo info);
        [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
        [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr window);
        [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr window, out int pid);
        [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr window, IntPtr after, int x, int y, int w, int h, uint flags);

        public static Rectangle MonitorBounds(IntPtr monitor)
        {
            var i = new MonitorInfo { Size = Marshal.SizeOf(typeof(MonitorInfo)) };
            if (!GetMonitorInfo(monitor, ref i)) return Screen.PrimaryScreen.Bounds;
            return Rectangle.FromLTRB(i.Monitor.Left, i.Monitor.Top, i.Monitor.Right, i.Monitor.Bottom);
        }

        public static uint WindowDpi(IntPtr window)
        {
            try { return GetDpiForWindow(window); }
            catch (EntryPointNotFoundException) { return 96; }
        }
    }
}
