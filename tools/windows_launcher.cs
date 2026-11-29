using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

[assembly: AssemblyTitle("青璃杀Godot")]
[assembly: AssemblyProduct("青璃杀Godot")]
[assembly: AssemblyVersion("0.1.0.63")]
[assembly: AssemblyFileVersion("0.1.0.63")]

internal static class Launcher
{
    [STAThread]
    private static int Main()
    {
        try
        {
            string root = AppDomain.CurrentDomain.BaseDirectory;
            RefreshIndex(root);
            string engine = Path.Combine(root, "qingli-runtime.exe");
            var start = new ProcessStartInfo(engine);
            start.WorkingDirectory = root; // Keep Godot sparse paths relative to the same root as the engine and its main PCK.
            start.UseShellExecute = false;
            using (Process child = Process.Start(start))
            {
                child.WaitForExit();
                return child.ExitCode;
            }
        }
        catch (Exception e)
        {
            MessageBox.Show("无法启动青璃杀Godot。\n" + e.Message, "青璃杀Godot",
                MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    private static void RefreshIndex(string root)
    {
        string assets = Path.Combine(root, "assets");
        string[] paths = File.ReadAllLines(Path.Combine(assets, "resource-layout.txt"), Encoding.UTF8);
        if (paths.Length == 0 || paths.Length > 250000)
            throw new InvalidDataException("资源目录索引无效，请恢复原 resource-layout.txt。");
        string index = Path.Combine(assets, "resource-index.pck");
        string temporary = index + "." + Guid.NewGuid().ToString("N") + ".tmp";
        try
        {
            using (var w = new BinaryWriter(new FileStream(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None)))
            {
                // Plain Godot v4 sparse PCK: the directory stores paths and current lengths, not payloads.
                w.Write(0x43504447u); w.Write(4u);
                w.Write(4u); w.Write(8u); w.Write(0u);
                w.Write(6u); w.Write(104UL); w.Write(104UL); w.Write(new byte[64]);
                w.Write((uint)paths.Length);
                var noHash = new byte[16];
                var padding = new byte[3];
                var unique = new System.Collections.Generic.HashSet<string>(StringComparer.OrdinalIgnoreCase);
                foreach (string path in paths)
                {
                    if (!(path.StartsWith("assets/local/", StringComparison.Ordinal)
                       || path.StartsWith(".godot/imported/", StringComparison.Ordinal)
                       || path.StartsWith("presentation/", StringComparison.Ordinal)
                       || path.StartsWith("appearance/", StringComparison.Ordinal))
                        || path.IndexOfAny(new[] { '\\', ':' }) != -1
                        || Array.Exists(path.Split('/'), part => part == ".." || part == "." || part.Length == 0)
                        || !unique.Add(path))
                        throw new InvalidDataException("资源路径无效：" + path);
                    string physical = Path.Combine(root, path.Replace('/', Path.DirectorySeparatorChar));
                    var file = new FileInfo(physical);
                    if (!file.Exists)
                        throw new FileNotFoundException("缺少散文件，请恢复后重试：" + path);
                    byte[] name = Encoding.UTF8.GetBytes(path);
                    int pad = (4 - name.Length % 4) % 4;
                    w.Write((uint)(name.Length + pad)); w.Write(name); w.Write(padding, 0, pad);
                    w.Write(0UL); w.Write((ulong)file.Length); w.Write(noHash); w.Write(0u);
                }
            }
            if (File.Exists(index))
                File.Replace(temporary, index, null);
            else
                File.Move(temporary, index);
        }
        finally
        {
            if (File.Exists(temporary))
                File.Delete(temporary);
        }
    }
}
