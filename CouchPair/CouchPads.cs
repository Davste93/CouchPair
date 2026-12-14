using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;

// Compiled in memory by the launcher. No service, virtual device, or global input hook.
public static class CouchPads
{
    [StructLayout(LayoutKind.Sequential)]
    struct State
    {
        public uint Packet;
        public ushort Buttons;
        public byte LeftTrigger, RightTrigger;
        public short LX, LY, RX, RY;
    }

    [DllImport("xinput1_4.dll")]
    static extern int XInputGetState(int slot, out State state);

    [DllImport("user32.dll")]
    static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    static extern uint GetWindowThreadProcessId(IntPtr handle, out uint pid);

    static bool Read(int slot, bool focused, out State state)
    {
        if (focused && XInputGetState(slot, out state) == 0) return true;
        state = new State();
        return false;
    }

    static void Write(BinaryWriter writer, State state)
    {
        writer.Write(state.Buttons);
        writer.Write(state.LeftTrigger);
        writer.Write(state.RightTrigger);
        writer.Write(state.LX);
        writer.Write(state.LY);
        writer.Write(state.RX);
        writer.Write(state.RY);
    }

    public static void Run(string file, int pid)
    {
        using (var game = Process.GetProcessById(pid))
        {
            if (game.ProcessName != "RaccoonGame-Win64-Shipping")
                throw new InvalidOperationException("Unexpected game process.");
            using (var stream = new FileStream(file, FileMode.CreateNew, FileAccess.Write, FileShare.ReadWrite))
            using (var writer = new BinaryWriter(stream))
            {
                var timer = Stopwatch.StartNew();
                var epoch = new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc);
                long last = -100;
                int sequence = 0, previousMask = -1;
                uint packet0 = 0, packet1 = 0;
                while (!game.HasExited)
                {
                    uint focus;
                    GetWindowThreadProcessId(GetForegroundWindow(), out focus);
                    State p0, p1;
                    int mask = Read(0, focus == pid, out p0) ? 1 : 0;
                    if (Read(1, focus == pid, out p1)) mask |= 2;

                    // A heartbeat lets Lua restore normal input if this process stops.
                    if (mask != previousMask || packet0 != p0.Packet || packet1 != p1.Packet ||
                        timer.ElapsedMilliseconds - last >= 70)
                    {
                        previousMask = mask;
                        packet0 = p0.Packet;
                        packet1 = p1.Packet;
                        last = timer.ElapsedMilliseconds;
                        // 36 bytes, little-endian. Matching counters guard against partial reads.
                        stream.Position = 0;
                        writer.Write(++sequence);
                        writer.Write((uint)(DateTime.UtcNow - epoch).TotalSeconds);
                        Write(writer, p0);
                        Write(writer, p1);
                        writer.Write(sequence);
                        writer.Flush();
                    }
                    Thread.Sleep(9);
                }
            }
        }
    }
}
