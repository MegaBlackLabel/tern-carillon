param(
	[Parameter(Mandatory = $true)][string]$Out
)

$src = @'
using System;
using System.Runtime.InteropServices;

public static class CarillonIdle {
    [StructLayout(LayoutKind.Sequential)]
    public struct LASTINPUTINFO {
        public uint cbSize;
        public uint dwTime;
    }

    [DllImport("user32.dll")]
    public static extern bool GetLastInputInfo(ref LASTINPUTINFO plii);

    [DllImport("kernel32.dll")]
    public static extern uint GetTickCount();

    public static uint Milliseconds() {
        LASTINPUTINFO info = new LASTINPUTINFO();
        info.cbSize = (uint)Marshal.SizeOf(info);
        if (!GetLastInputInfo(ref info)) {
            return 0;
        }
        return (uint)(GetTickCount() - info.dwTime);
    }
}
'@

Add-Type -TypeDefinition $src
[CarillonIdle]::Milliseconds() | Out-File -FilePath $Out -Encoding ascii
