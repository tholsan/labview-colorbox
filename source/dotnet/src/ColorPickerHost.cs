using System;
using System.Collections.Generic;
using System.Reflection;
using System.Threading;

[assembly: AssemblyTitle("ColorPickerHost")]
[assembly: AssemblyVersion("0.6.0.0")]          // the VIs refer to this one; see "If you change something" in the README before you raise it
[assembly: AssemblyFileVersion("0.6.0.0")]

namespace ColorPicker
{
    /// <summary>
    /// The only type LabVIEW uses. Strings in, strings out; no method blocks. Objects are cheap: they share one
    /// window and one browser, which stay warm between openings. Only one picker is open at a time.
    /// </summary>
    public sealed class ColorPickerHost : IDisposable
    {
        // The window holds the session, never this object. When LabVIEW drops the reference without
        // Dispose (an aborted VI), the finalizer can therefore still close the picker.
        private readonly Session session = new Session();

        static ColorPickerHost()
        {
            // Must run before any WebView2 type is touched. Only PickerWindow touches them.
            AppDomain.CurrentDomain.AssemblyResolve += Files.Resolve;
            AppDomain.CurrentDomain.DomainUnload += (s, e) => Engine.Stop();
        }

        public ColorPickerHost() { }

        ~ColorPickerHost() { session.Dispose(); }

        /// <summary>
        /// Starts the browser in the background and returns at once, so that the first Open is as quick as the later ones.
        /// The browser then stays ready until the program ends. Never fails: if something is wrong, Open reports it.
        /// </summary>
        public void Preload() { Engine.Preload(); }

        /// <summary>Opens the picker. One that is already open, from any object, is cancelled.</summary>
        public void Open(string optionsJson)
        {
            try { session.Open(optionsJson); }
            catch (Exception ex) { session.Messages.Error(ex.Message); }
        }

        /// <summary>The next message as JSON, or an empty string.</summary>
        public string Poll() { return session.Poll(); }

        public void Close() { session.Close(); }

        public void Dispose()
        {
            session.Dispose();
            GC.SuppressFinalize(this);
        }
    }

    /// <summary>One caller: its messages and when it last asked for them.</summary>
    internal sealed class Session
    {
        private static int lastId;
        public readonly MessageQueue Messages = new MessageQueue();
        private volatile bool disposed;
        private int lastPoll;

        public int MillisecondsSincePoll { get { return unchecked(Environment.TickCount - Volatile.Read(ref lastPoll)); } }

        public void Open(string json)
        {
            Volatile.Write(ref lastPoll, Environment.TickCount);
            int id = Interlocked.Increment(ref lastId);     // unique among all callers, because they share the page
            Messages.Begin(id);
            if (disposed) throw new ObjectDisposedException(null, "The color picker has been disposed.");
            PickerOptions options = PickerOptions.Parse(json);      // throws with a readable text
            options.Owner = this;
            options.Id = id;
            options.OpenedAt = Environment.TickCount;
            Engine.Run(this, w => w.Open(options), true);
        }

        public string Poll()
        {
            Volatile.Write(ref lastPoll, Environment.TickCount);
            return Messages.Next();
        }

        public void Close()
        {
            Messages.End();
            Engine.Run(this, w => w.CloseFor(this), false);
        }

        public void Dispose()
        {
            if (disposed) return;
            disposed = true;
            Close();
        }
    }

    /// <summary>The picker thread, shared by all callers. Started when needed, ended when nobody has used it for a while.</summary>
    internal static class Engine
    {
        public static int IdleMilliseconds = 5 * 60 * 1000;     // the browser uses memory while it waits

        public static volatile bool KeepReady;                  // after Preload: no idle time

        private static readonly object gate = new object();
        private static readonly List<Action<PickerWindow>> waiting = new List<Action<PickerWindow>>();
        private static Thread thread;           // the current one; an ending thread is no longer here
        private static PickerWindow window;     // null until the thread is up
        private static Session latest;
        private static int posted;              // actions on their way to the window

        public static void Preload()
        {
            KeepReady = true;
            Run(null, w => w.Preload(), true);
        }

        /// <summary>Runs an action on the picker thread, in order. Never waits for it. The session is told if the thread cannot start.</summary>
        public static void Run(Session session, Action<PickerWindow> action, bool start)
        {
            lock (gate)
            {
                if (start && session != null) latest = session;
                if (window != null) { Post(action); return; }
                if (thread == null && !start) return;
                waiting.Add(action);
                if (thread != null) return;
                thread = new Thread(ThreadMain);
                thread.SetApartmentState(ApartmentState.STA);
                thread.IsBackground = true;     // never keeps LabVIEW or a built exe alive
                thread.Name = "ColorPickerHost";
                thread.Start();
            }
        }

        private static void Post(Action<PickerWindow> action)
        {
            PickerWindow w = window;
            posted++;
            w.Post(() => { lock (gate) posted--; action(w); });
        }

        private static void ThreadMain()
        {
            Session starter;
            lock (gate) starter = latest;
            try
            {
                Files.CheckManaged();       // before the first use of PickerWindow, which needs them
                PickerWindow.RunMessageLoop(w =>
                {
                    lock (gate)
                    {
                        window = w;
                        posted = 0;
                        foreach (Action<PickerWindow> action in waiting) Post(action);
                        waiting.Clear();
                    }
                });
            }
            catch (Exception ex)
            {
                lock (gate) if (latest != null) starter = latest;
                if (starter != null) starter.Messages.Error("The color picker could not start: " + ex.Message);
            }
            finally
            {
                lock (gate) if (thread == Thread.CurrentThread) { thread = null; window = null; waiting.Clear(); }
            }
        }

        /// <summary>Lets the picker thread end, unless a request is on its way to it. Called on that thread.</summary>
        public static bool Retire()
        {
            lock (gate)
            {
                if (thread != Thread.CurrentThread) return true;
                if (posted > 0) return false;
                thread = null;
                window = null;
                latest = null;
                return true;
            }
        }

        /// <summary>LabVIEW unloads the application domain, for example when a project is closed.</summary>
        public static void Stop()
        {
            Thread ending;
            lock (gate)
            {
                ending = thread;
                if (window != null) Post(w => w.Shutdown());
            }
            if (ending != null) ending.Join(3000);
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
        private int current;

        public void Begin(int id)
        {
            lock (gate) { items.Clear(); lastIsChange = false; ended = false; current = id; }
        }

        public void End() { lock (gate) ended = true; }

        public void Add(int id, Dictionary<string, object> message, bool isFinal)
        {
            string json = Json.Write(message);
            bool isChange = (string)message["type"] == "change";
            lock (gate)
            {
                if (ended || id != current) return;
                if (isChange && lastIsChange) items[items.Count - 1] = json;
                else items.Add(json);
                lastIsChange = isChange;
                ended = isFinal;
            }
        }

        public void Error(string text)
        {
            Add(current, new Dictionary<string, object> { { "type", "error" }, { "text", text } }, true);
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
}
