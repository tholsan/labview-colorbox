using System;
using System.Collections.Generic;
using System.Drawing;
using System.Text.RegularExpressions;

namespace ColorPicker
{
    internal sealed class PickerOptions
    {
        public Dictionary<string, object> Values;       // passed on to the page as they are
        public string Title;
        public int Session;
        public int OpenedAt;
        public bool HasPosition;
        public IntPtr Monitor;                          // the position as a fraction of this monitor, because
        public double FractionX, FractionY;             // the caller's pixels are not ours if it is not DPI-aware

        public static PickerOptions Parse(string json)
        {
            Dictionary<string, object> v;
            try { v = Json.ReadObject(json ?? ""); }
            catch (Exception ex) { throw new ArgumentException("The options are not valid JSON: " + ex.Message); }
            if (v == null) throw new ArgumentException("The options are not a JSON object.");
            object color;
            if (!v.TryGetValue("color", out color) || !Regex.IsMatch(color as string ?? "", "^#[0-9A-Fa-f]{6}$"))
                throw new ArgumentException("The option \"color\" must be a color such as \"#0F6CBD\".");

            var o = new PickerOptions { Values = v };
            object title;
            o.Title = v.TryGetValue("title", out title) && title is string ? (string)title : "Välj färg";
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
