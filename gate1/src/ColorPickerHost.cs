using System;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using System.Threading;

[assembly: AssemblyTitle("ColorPickerHost")]
[assembly: AssemblyVersion("0.1.0.0")]
[assembly: AssemblyFileVersion("0.1.0.0")]

namespace ColorPicker
{
    /// <summary>The only type LabVIEW uses. Strings in, strings out; no method blocks.</summary>
    public sealed class ColorPickerHost : IDisposable
    {
        // The picker thread holds the session and the window, never this object. When LabVIEW drops the
        // reference without Dispose (an aborted VI), the finalizer can therefore still shut it down.
        private readonly Session session = new Session();

        static ColorPickerHost()
        {
            // Must run before any WebView2 type is touched. Only PickerWindow touches them.
            AppDomain.CurrentDomain.AssemblyResolve += Files.ResolveEmbedded;
        }

        public ColorPickerHost() { }

        ~ColorPickerHost() { session.Shutdown(); }

        public void Open(string optionsJson)
        {
            try { session.Open(optionsJson); }
            catch (Exception ex) { session.Messages.Error(ex.Message); }
        }

        public string Poll() { return session.Poll(); }

        public void Close() { session.Close(); }

        public void Dispose()
        {
            session.Shutdown();
            GC.SuppressFinalize(this);
        }
    }

    /// <summary>State shared between the caller's thread and the picker thread.</summary>
    internal sealed class Session
    {
        public readonly MessageQueue Messages = new MessageQueue();
        private readonly object gate = new object();
        private Thread thread;
        private Action<Action> post;            // runs an action on the picker thread; null until it is up
        private PickerWindow window;
        private Action waiting;                 // the latest request made before the thread was up
        private bool shutdown;
        private int lastPoll = Environment.TickCount;

        public int MillisecondsSincePoll { get { return unchecked(Environment.TickCount - Volatile.Read(ref lastPoll)); } }

        public void Open(string json)
        {
            Volatile.Write(ref lastPoll, Environment.TickCount);
            int id = Messages.Begin();
            if (shutdown) { Messages.Error("The color picker has been disposed."); return; }
            PickerOptions options = PickerOptions.Parse(json);      // throws with a readable text
            options.Session = id;
            options.OpenedAt = Environment.TickCount;
            Run(() => window.Open(options));
        }

        public string Poll()
        {
            Volatile.Write(ref lastPoll, Environment.TickCount);
            return Messages.Next();
        }

        public void Close()
        {
            Messages.End();
            lock (gate) { if (thread == null) return; }
            Run(() => window.HideWindow());
        }

        public void Shutdown()
        {
            lock (gate)
            {
                if (shutdown) return;
                shutdown = true;
                if (post != null) post(() => window.Shutdown());
            }
            Messages.End();
        }

        private void Run(Action action)
        {
            lock (gate)
            {
                if (shutdown) return;
                if (post != null) { post(action); return; }
                waiting = action;
                if (thread != null) return;
                thread = new Thread(ThreadMain);
                thread.SetApartmentState(ApartmentState.STA);
                thread.IsBackground = true;     // never keeps LabVIEW or a built exe alive
                thread.Name = "ColorPickerHost";
                thread.Start();
            }
        }

        private void ThreadMain()
        {
            try
            {
                PickerWindow.RunMessageLoop(this, w =>
                {
                    lock (gate)
                    {
                        window = w;
                        post = w.Post;
                        if (shutdown) post(() => window.Shutdown());
                        else if (waiting != null) post(waiting);
                        waiting = null;
                    }
                });
            }
            catch (Exception ex) { Messages.Error("The color picker could not start: " + ex.Message); }
            finally { lock (gate) { post = null; thread = null; window = null; } }
        }
    }

    /// <summary>
    /// Messages to LabVIEW. Unread changes are merged. accept, cancel and error end the session:
    /// they are always delivered and nothing is added after them.
    /// </summary>
    internal sealed class MessageQueue
    {
        private readonly object gate = new object();
        private readonly List<string> items = new List<string>();
        private bool lastIsChange;
        private bool ended = true;
        private int session;

        public int Begin()
        {
            lock (gate) { items.Clear(); lastIsChange = false; ended = false; return ++session; }
        }

        public void End() { lock (gate) ended = true; }

        public void Add(int from, string json, bool isChange, bool isFinal)
        {
            lock (gate)
            {
                if (ended || from != session) return;
                if (isChange && lastIsChange) items[items.Count - 1] = json;
                else items.Add(json);
                lastIsChange = isChange;
                ended = isFinal;
            }
        }

        public void Error(string text)
        {
            var message = new Dictionary<string, object> { { "type", "error" }, { "text", text } };
            Add(session, Json.Write(message), false, true);
        }

        public string Next()
        {
            lock (gate)
            {
                if (items.Count == 0) return "";
                string first = items[0];
                items.RemoveAt(0);
                if (items.Count == 0) lastIsChange = false;
                return first;
            }
        }
    }

    internal static class Json
    {
        public static string Write(object value)
        {
            return new System.Web.Script.Serialization.JavaScriptSerializer().Serialize(value);
        }

        public static Dictionary<string, object> ReadObject(string json)
        {
            return new System.Web.Script.Serialization.JavaScriptSerializer().DeserializeObject(json) as Dictionary<string, object>;
        }
    }

    internal static class Files
    {
        // The module id changes with every build, so a new DLL never meets an old build's files.
        private static readonly string Root = Path.Combine(
            Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ColorPickerHost");
        private static readonly string Version = typeof(Files).Assembly.GetName().Version + "-" +
            typeof(Files).Module.ModuleVersionId.ToString("N").Substring(0, 8);

        public static Assembly ResolveEmbedded(object sender, ResolveEventArgs e)
        {
            string name = new AssemblyName(e.Name).Name;
            if (!name.StartsWith("Microsoft.Web.WebView2.", StringComparison.Ordinal)) return null;
            foreach (Assembly loaded in AppDomain.CurrentDomain.GetAssemblies())
                if (loaded.FullName == e.Name) return loaded;
            byte[] bytes = Read(name + ".dll");
            return bytes == null ? null : Assembly.Load(bytes);
        }

        /// <summary>Extracts the page and returns its folder.</summary>
        public static string PageFolder()
        {
            string folder = Path.Combine(Root, Version, "page");
            Extract("picker.html", folder, "picker.html");
            return folder;
        }

        /// <summary>Extracts the native loader for this process and returns its folder.</summary>
        public static string LoaderFolder()
        {
            string bits = Environment.Is64BitProcess ? "x64" : "x86";
            string folder = Path.Combine(Root, Version, bits);
            Extract("WebView2Loader." + bits + ".dll", folder, "WebView2Loader.dll");
            return folder;
        }

        /// <summary>One per program and bitness: programs that differ in DPI mode cannot share a browser.</summary>
        public static string UserDataFolder()
        {
            string exe = Path.GetFileNameWithoutExtension(System.Windows.Forms.Application.ExecutablePath);
            return Path.Combine(Root, "WebView2", exe + (Environment.Is64BitProcess ? "-x64" : "-x86"));
        }

        private static void Extract(string resource, string folder, string name)
        {
            byte[] wanted = Read(resource);
            if (wanted == null) throw new FileNotFoundException("The color picker's file " + resource + " is missing from ColorPickerHost.dll.");
            string path = Path.Combine(folder, name);
            if (Same(path, wanted)) return;
            Directory.CreateDirectory(folder);
            File.WriteAllBytes(path, wanted);
        }

        private static bool Same(string path, byte[] wanted)
        {
            if (!File.Exists(path)) return false;
            byte[] found = File.ReadAllBytes(path);
            if (found.Length != wanted.Length) return false;
            for (int i = 0; i < found.Length; i++) if (found[i] != wanted[i]) return false;
            return true;
        }

        private static byte[] Read(string resource)
        {
            using (Stream s = typeof(Files).Assembly.GetManifestResourceStream(resource))
            {
                if (s == null) return null;
                var copy = new MemoryStream();
                s.CopyTo(copy);
                return copy.ToArray();
            }
        }
    }
}
