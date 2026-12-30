using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.Text.RegularExpressions;

namespace ColorPicker
{
    /// <summary>What the caller asked for. Only "color" is required, and not even that with "mode":"catch"; the README lists all options.</summary>
    internal sealed class PickerOptions
    {
        public Dictionary<string, object> Values;       // passed on to the page as they are, plus the language
        public string Title;
        public Session Owner;
        public int Id;
        public int OpenedAt;
        public bool HasPosition;
        public IntPtr Monitor;                          // the position as a fraction of this monitor, because
        public double FractionX, FractionY;             // the caller's pixels are not ours if it is not DPI-aware

        // The languages, the same as TEXTS in picker.html, with the window titles of the picker and the catcher
        static readonly Dictionary<string, string[]> Titles = new Dictionary<string, string[]>
        {
            { "en", new[] { "Select color", "Catch colors" } },
            { "sv", new[] { "Välj färg", "Hämta färger" } },
            { "de", new[] { "Farbe wählen", "Farben aufnehmen" } },
            { "fr", new[] { "Choisir une couleur", "Relever des couleurs" } }
        };

        public static PickerOptions Parse(string json)
        {
            Dictionary<string, object> v;
            try { v = Json.ReadObject(json ?? ""); }
            catch (Exception ex) { throw new ArgumentException("The options are not valid JSON: " + ex.Message); }
            if (v == null) throw new ArgumentException("The options are not a JSON object.");
            object color, mode;
            bool catching = v.TryGetValue("mode", out mode) && mode as string == "catch";
            if (catching) v["color"] = "#000000";
            if (!v.TryGetValue("color", out color) || !Regex.IsMatch(color as string ?? "", "^#[0-9A-Fa-f]{6}$"))
                throw new ArgumentException("The option \"color\" must be a color such as \"#0F6CBD\".");

            object language;
            v.TryGetValue("language", out language);
            string wanted = language as string;
            if (string.IsNullOrEmpty(wanted)) wanted = CultureInfo.InstalledUICulture.TwoLetterISOLanguageName;
            if (!Titles.ContainsKey(wanted)) wanted = "en";
            v["language"] = wanted;

            var o = new PickerOptions { Values = v };
            object title;
            v.TryGetValue("title", out title);
            o.Title = title as string;
            if (string.IsNullOrEmpty(o.Title)) o.Title = Titles[wanted][catching ? 1 : 0];
            object x, y;
            if (v.TryGetValue("x", out x) && v.TryGetValue("y", out y) && x != null && y != null)
            {
                var p = new Point((int)Convert.ToDouble(x), (int)Convert.ToDouble(y));
                o.Monitor = Native.MonitorFromPoint(p, 2);
                Rectangle m = Native.MonitorBounds(o.Monitor);      // in the calling thread's pixels
                o.FractionX = (p.X - m.X) / (double)m.Width;
                o.FractionY = (p.Y - m.Y) / (double)m.Height;
                o.HasPosition = true;
            }
            return o;
        }
    }
}
