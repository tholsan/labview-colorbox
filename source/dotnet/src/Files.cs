using System;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;

namespace ColorPicker
{
    /// <summary>Where the picker finds Microsoft's WebView2 files, its page and its data. Nothing is unpacked.</summary>
    internal static class Files
    {
        private const string Loader = "WebView2Loader.dll";
        private const string Managed = "Microsoft.Web.WebView2.";

        /// <summary>
        /// The folders to look in. LabVIEW's editor runs a copy of this DLL from .NET's cache; Location is then in the cache, and only
        /// CodeBase tells where the DLL came from. A program built with LabVIEW loads this DLL from memory, so it does not know its own folder.
        /// The native loader does: a VI links to it, so LabVIEW has already loaded it from the folder with the program's DLLs.
        /// </summary>
        private static IEnumerable<string> Folders()
        {
            Assembly me = typeof(Files).Assembly;
            if (me.Location.Length > 0)
            {
                yield return Path.GetDirectoryName(PathOf(me.CodeBase));
                yield return Path.GetDirectoryName(me.Location);
            }
            IntPtr module = GetModuleHandle(Loader);
            var path = new StringBuilder(32768);
            if (module != IntPtr.Zero && GetModuleFileName(module, path, path.Capacity) > 0) yield return Path.GetDirectoryName(path.ToString());
            yield return Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "data");
            yield return AppDomain.CurrentDomain.BaseDirectory;
        }

        /// <summary>file:///C:/folder/x.dll or file://server/share/x.dll as a path. Uri would cut the path at a #, which CodeBase does not escape.</summary>
        private static string PathOf(string codeBase)
        {
            string path = codeBase.StartsWith("file:///", StringComparison.OrdinalIgnoreCase) ? codeBase.Substring(8) : codeBase.Substring(5);
            return path.Replace('/', '\\');
        }

        private static string Find(string file)
        {
            foreach (string folder in Folders())
                if (File.Exists(Path.Combine(folder, file))) return Path.Combine(folder, file);
            return null;
        }

        private static Assembly Loaded(Predicate<AssemblyName> wanted)
        {
            foreach (Assembly a in AppDomain.CurrentDomain.GetAssemblies()) if (wanted(a.GetName())) return a;
            return null;
        }

        /// <summary>For AssemblyResolve: .NET does not look beside a DLL that was loaded from memory.</summary>
        public static Assembly Resolve(object sender, ResolveEventArgs e)
        {
            if (!e.Name.StartsWith(Managed, StringComparison.Ordinal)) return null;
            Assembly loaded = Loaded(n => n.FullName == e.Name);
            if (loaded != null) return loaded;
            string path = Find(new AssemblyName(e.Name).Name + ".dll");
            return path == null ? null : Assembly.LoadFrom(path);
        }

        /// <summary>Gives a missing file a readable error.</summary>
        public static void CheckManaged()
        {
            foreach (string name in new[] { Managed + "Core", Managed + "WinForms" })
                if (Find(name + ".dll") == null && Loaded(n => n.Name == name) == null) throw Missing(name + ".dll");
        }

        /// <summary>The folder of the native loader for this process: in Microsoft's layout, or directly beside the others as in a built program.</summary>
        public static string LoaderFolder()
        {
            string path = Find(Path.Combine("runtimes", Environment.Is64BitProcess ? "win-x64" : "win-x86", "native", Loader)) ?? Find(Loader);
            if (path == null) throw Missing(Loader);
            return Path.GetDirectoryName(path);
        }

        public static Stream Page() { return typeof(Files).Assembly.GetManifestResourceStream("picker.html"); }

        /// <summary>One per program and bitness: programs that differ in DPI mode cannot share a browser.</summary>
        public static string UserDataFolder()
        {
            string exe = Path.GetFileNameWithoutExtension(System.Windows.Forms.Application.ExecutablePath);
            return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ColorPickerHost", "WebView2",
                exe + (Environment.Is64BitProcess ? "-x64" : "-x86"));
        }

        private static Exception Missing(string file)
        {
            return new FileNotFoundException("The color picker's file " + file + " is missing. Looked in " + string.Join("; ", Folders()) + ".");
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        private static extern IntPtr GetModuleHandle(string name);

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
        private static extern int GetModuleFileName(IntPtr module, StringBuilder path, int size);
    }
}
