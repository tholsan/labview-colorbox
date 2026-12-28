using System;
using System.IO;
using System.Reflection;

namespace ColorPicker
{
    /// <summary>The files embedded in the DLL.</summary>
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
