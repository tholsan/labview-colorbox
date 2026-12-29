# Makes the VIs refer to another assembly version of ColorPickerHost.dll, without LabVIEW.
# Run it after AssemblyVersion has been raised in src\ColorPickerHost.cs and build.ps1 has been run. Close LabVIEW first.
#   .\Set-AssemblyVersion.ps1            the version of ..\Color Picker\ColorPickerHost.dll, in every VI under source
#   .\Set-AssemblyVersion.ps1 -List      only shows what the VIs refer to
# Needs only Windows PowerShell 5.1 or PowerShell 7.
#
# LabVIEW writes the version in two places in a VI: in the links to the DLL (blocks LIvi and LIbd), and in the block diagram (BDHb, packed
# with zlib). Only those texts are changed, and the checksum of the diagram in the password block (BDPW), or else LabVIEW says "Another user
# tampered with the VI password". Every other block, and the LabVIEW version of the file, stays as it was. A VI with a password is refused.
# The new version must have as many characters as the old one (0.6.0.0 to 0.7.0.0 or 1.0.0.0 works, 0.9.0.0 to 0.10.0.0 does not).
param([string]$Version, [string]$Folder = (Join-Path $PSScriptRoot '..'), [switch]$List)
$ErrorActionPreference = 'Stop'
if (-not $Version) { $Version = [Reflection.AssemblyName]::GetAssemblyName((Resolve-Path (Join-Path $PSScriptRoot '..\Color Picker\ColorPickerHost.dll')).Path).Version.ToString() }
if ($Version -notmatch '^\d+\.\d+\.\d+\.\d+$') { throw "'$Version' is not a version like 0.6.0.0." }
if (-not $List -and (Get-Process LabVIEW -ErrorAction SilentlyContinue)) { throw 'Close LabVIEW first. It may have the VIs in memory and write the old version back.' }

Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.IO; using System.IO.Compression; using System.Security.Cryptography; using System.Text; using System.Text.RegularExpressions;
public static class VersionInVi {
    static readonly Encoding Latin1 = Encoding.GetEncoding(28591);          // one character per byte, both ways
    static readonly Regex Name = new Regex(@"(ColorPickerHost(?:, Version=|[\x07-\x17]))(\d+\.\d+\.\d+\.\d+)(?=, Culture=|\x07neutral)");
    class Section { public string Block; public int Entry, Start; public byte[] Data; }

    static uint Get(byte[] b, int i) { return (uint)(b[i] << 24 | b[i + 1] << 16 | b[i + 2] << 8 | b[i + 3]); }
    static void Put(byte[] b, int i, long v) { b[i] = (byte)(v >> 24); b[i + 1] = (byte)(v >> 16); b[i + 2] = (byte)(v >> 8); b[i + 3] = (byte)v; }

    // The file: a header, the data (each section with its length first, on a multiple of 4), and a list that says where each section starts.
    static List<Section> Read(byte[] file, out int info, out int data) {
        if (file.Length < 64 || Latin1.GetString(file, 0, 4) != "RSRC") throw new InvalidDataException("Not a LabVIEW file.");
        info = (int)Get(file, 16); data = (int)Get(file, 24);
        int blocks = info + (int)Get(file, info + 44), count = (int)Get(file, blocks) + 1;
        var list = new List<Section>();
        for (int i = 0; i < count; i++) {
            int b = blocks + 4 + 12 * i, sections = (int)Get(file, b + 4) + 1, first = blocks + (int)Get(file, b + 8);
            for (int k = 0; k < sections; k++) {
                var s = new Section { Block = Latin1.GetString(file, b, 4), Entry = first + 20 * k - info }; s.Start = (int)Get(file, first + 20 * k + 12);
                s.Data = new byte[Get(file, data + s.Start)]; Array.Copy(file, data + s.Start + 4, s.Data, 0, s.Data.Length);
                list.Add(s);
            }
        }
        list.Sort((x, y) => x.Start.CompareTo(y.Start));
        return list;
    }
    static byte[] Unpack(byte[] d) {                                        // the unpacked length, then a zlib stream. null: not packed
        if (d.Length < 11 || d[4] != 0x78 || (d[4] * 256 + d[5]) % 31 != 0) return null;
        try {
            using (var z = new DeflateStream(new MemoryStream(d, 6, d.Length - 6), CompressionMode.Decompress)) using (var o = new MemoryStream()) {
                z.CopyTo(o); return o.Length == Get(d, 0) ? o.ToArray() : null;
            }
        } catch (InvalidDataException) { return null; }
    }
    static byte[] Pack(byte[] u) {
        var o = new MemoryStream(); var n = new byte[4]; Put(n, 0, u.Length); o.Write(n, 0, 4); o.WriteByte(0x78); o.WriteByte(0x9C);
        using (var z = new DeflateStream(o, CompressionLevel.Optimal, true)) z.Write(u, 0, u.Length);
        uint a = 1, b = 0; foreach (byte x in u) { a = (a + x) % 65521; b = (b + a) % 65521; }
        Put(n, 0, (long)b << 16 | a); o.Write(n, 0, 4); return o.ToArray();
    }
    static byte[] Md5(byte[] a, int from) { using (var m = MD5.Create()) return m.ComputeHash(a, from, a.Length - from); }
    // BDPW: MD5 of the password, a checksum of the settings, and a checksum of that one and the diagram (without the length in its first 4 bytes)
    static byte[] DiagramChecksum(byte[] password, byte[] diagram) {
        var both = new byte[32]; Array.Copy(password, 16, both, 0, 16); Md5(diagram, 4).CopyTo(both, 16); return Md5(both, 0);
    }
    static byte[] Replace(byte[] d, string version, List<string> found) {   // null: nothing to change. 0.0.0.0 means "any version" and is left alone
        bool changed = false;
        string t = Name.Replace(Latin1.GetString(d), m => {
            string was = m.Groups[2].Value;
            if (was == "0.0.0.0") return m.Value;
            found.Add(was);
            if (version == null || was == version) return m.Value;
            if (was.Length != version.Length) throw new InvalidOperationException("The VI has " + was + ". " + version + " must have as many characters.");
            changed = true; return m.Groups[1].Value + version;
        });
        return changed ? Latin1.GetBytes(t) : null;
    }
    // Returns the versions that were found. Writes the file only if one of them is changed. version = null: only look
    public static string[] Set(string path, string version) {
        byte[] file = File.ReadAllBytes(path); int info, data; var sections = Read(file, out info, out data);
        var found = new List<string>(); bool changed = false;
        foreach (var s in sections) {
            byte[] unpacked = Unpack(s.Data), next = Replace(unpacked ?? s.Data, version, found);
            if (next == null) continue;
            if (s.Block == "BDHb") {
                byte[] p = sections.Find(x => x.Block == "BDPW").Data, sum = new byte[16]; Array.Copy(p, 32, sum, 0, 16);
                if (BitConverter.ToString(p, 0, 16) != BitConverter.ToString(Md5(new byte[0], 0))) throw new InvalidOperationException("The VI has a password.");
                if (BitConverter.ToString(sum) != BitConverter.ToString(DiagramChecksum(p, unpacked))) throw new InvalidDataException("The checksum in the VI is not the expected one.");
                DiagramChecksum(p, next).CopyTo(p, 32);
            }
            s.Data = unpacked == null ? next : Pack(next); changed = true;
        }
        if (!changed) return found.ToArray();
        var list = new byte[file.Length - info]; Array.Copy(file, info, list, 0, list.Length);
        var o = new MemoryStream(); o.Write(file, 0, data); var n = new byte[4];
        foreach (var s in sections) {
            Put(list, s.Entry + 12, o.Length - data); Put(n, 0, s.Data.Length); o.Write(n, 0, 4); o.Write(s.Data, 0, s.Data.Length);
            while ((o.Length - data) % 4 != 0) o.WriteByte(0);
        }
        long newInfo = o.Length; o.Write(list, 0, list.Length); byte[] r = o.ToArray();
        foreach (long header in new long[] { 0, newInfo }) { Put(r, (int)header + 16, newInfo); Put(r, (int)header + 28, newInfo - data); }
        int i2, d2; var check = Read(r, out i2, out d2);                    // read it back before it is written
        if (check.Count != sections.Count) throw new InvalidDataException("The new file cannot be read back.");
        for (int i = 0; i < check.Count; i++) if (Latin1.GetString(check[i].Data) != Latin1.GetString(sections[i].Data)) throw new InvalidDataException("The new file cannot be read back.");
        File.WriteAllBytes(path, r); return found.ToArray();
    }
}
'@

$files = Get-ChildItem $Folder -Recurse -File | Where-Object { $_.Extension -in '.vi', '.vim', '.vit', '.ctl' }
# First a look at all of them, so that a VI that cannot be changed stops the script before any file is written
$found = foreach ($f in $files) {
    $versions = @([VersionInVi]::Set($f.FullName, [NullString]::Value))
    if (-not $versions) { continue }
    if (-not $List -and ($versions | Where-Object { $_.Length -ne $Version.Length })) { throw "$($f.Name) refers to $($versions[0]). $Version must have as many characters. Nothing was changed." }
    [pscustomobject]@{ VI = $f.FullName; Was = ($versions | Select-Object -Unique) -join ', '; Places = $versions.Count }
}
foreach ($f in $found) {
    if ($List) { "$($f.Was)  $($f.VI)"; continue }
    if ($f.Was -eq $Version) { "unchanged  $Version  $($f.VI)"; continue }
    [void][VersionInVi]::Set($f.VI, $Version)
    "$($f.Was) -> $Version, $($f.Places) places  $($f.VI)"
}
if (-not $found) { Write-Warning "No VI under $Folder refers to ColorPickerHost." }
