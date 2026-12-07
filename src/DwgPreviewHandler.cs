// DWG preview handler for Outlook (classic) and Windows Explorer.
// Written for the C# 5 compiler that ships with .NET Framework 4.x.
using System;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
using System.Threading;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace DwgPreview
{
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT
    {
        public int Left, Top, Right, Bottom;
        public Rectangle ToRectangle() { return Rectangle.FromLTRB(Left, Top, Right, Bottom); }
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct MSG
    {
        public IntPtr hwnd;
        public uint message;
        public IntPtr wParam, lParam;
        public uint time;
        public int x, y;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct FRAMEINFO
    {
        public uint cb;
        public bool fMDIApp;
        public IntPtr hwndFrame, haccel;
        public uint cAccelEntries;
    }

    [ComImport, Guid("8895b1c6-b41f-4c1c-a562-0d564250836f"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IPreviewHandler
    {
        void SetWindow(IntPtr hwnd, ref RECT rect);
        void SetRect(ref RECT rect);
        void DoPreview();
        void Unload();
        void SetFocus();
        void QueryFocus(out IntPtr phwnd);
        [PreserveSig] uint TranslateAccelerator(ref MSG pmsg);
    }

    [ComImport, Guid("b824b49d-22ac-4161-ac8a-9916e8fa3f7f"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IInitializeWithStream
    {
        void Initialize(IStream stream, uint grfMode);
    }

    [ComImport, Guid("fc4801a3-2ba9-11cf-a229-00aa003d7352"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IObjectWithSite
    {
        void SetSite([MarshalAs(UnmanagedType.IUnknown)] object pUnkSite);
        void GetSite(ref Guid riid, [MarshalAs(UnmanagedType.IUnknown)] out object ppvSite);
    }

    [ComImport, Guid("00000114-0000-0000-C000-000000000046"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IOleWindow
    {
        void GetWindow(out IntPtr phwnd);
        void ContextSensitiveHelp([MarshalAs(UnmanagedType.Bool)] bool fEnterMode);
    }

    [ComImport, Guid("fec87aaf-35f9-447a-adb7-20234491401a"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IPreviewHandlerFrame
    {
        void GetWindowContext(ref FRAMEINFO pinfo);
        [PreserveSig] uint TranslateAccelerator(ref MSG pmsg);
    }

    internal static class Log
    {
        public static void Write(string text)
        {
            try
            {
                string dir = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "DwgPreview");
                Directory.CreateDirectory(dir);
                File.AppendAllText(Path.Combine(dir, "log.txt"),
                    DateTime.Now.ToString("yyyy-MM-dd HH:mm:ss.fff") + " [t" + Thread.CurrentThread.ManagedThreadId +
                    " " + Thread.CurrentThread.GetApartmentState() + "] " + text + "\r\n");
            }
            catch (Exception) { /* logging must never break the preview */ }
        }
    }

    // All windows live on one dedicated STA thread with its own message loop, because
    // COM calls into a .NET preview handler may arrive on other threads.
    internal static class Ui
    {
        private static readonly object Gate = new object();
        private static Control invoker;

        public static void Run(string name, MethodInvoker action)
        {
            Log.Write(name);
            try { Invoker.Invoke(action); }
            catch (Exception ex)
            {
                Log.Write(name + " FAILED: " + ex);
                throw;
            }
        }

        private static Control Invoker
        {
            get
            {
                lock (Gate)
                {
                    if (invoker == null) Start();
                    return invoker;
                }
            }
        }

        private static void Start()
        {
            ManualResetEvent ready = new ManualResetEvent(false);
            Thread thread = new Thread(delegate()
            {
                Application.ThreadException += delegate(object s, ThreadExceptionEventArgs e) { Log.Write("UI thread: " + e.Exception); };
                Control control = new Control();
                IntPtr force = control.Handle;
                invoker = control;
                ready.Set();
                Application.Run();
            });
            thread.SetApartmentState(ApartmentState.STA);
            thread.IsBackground = true;
            thread.Start();
            ready.WaitOne();
        }
    }

    [ComVisible(true), Guid("7B0F2C51-9D4E-4A8B-B6E3-2F1A5C8D9E40"), ClassInterface(ClassInterfaceType.None)]
    [ProgId("DwgPreview.Handler")]
    public sealed class DwgPreviewHandler : IPreviewHandler, IInitializeWithStream, IObjectWithSite, IOleWindow
    {
        [DllImport("user32.dll")] static extern IntPtr SetParent(IntPtr child, IntPtr parent);
        [DllImport("user32.dll")] static extern IntPtr GetFocus();

        internal static readonly string BaseDir;

        static DwgPreviewHandler()
        {
            BaseDir = Path.GetDirectoryName(new Uri(Assembly.GetExecutingAssembly().CodeBase).LocalPath);
            // prevhost.exe does not look for dependencies next to this DLL.
            AppDomain.CurrentDomain.AssemblyResolve += delegate(object s, ResolveEventArgs e)
            {
                string path = Path.Combine(BaseDir, new AssemblyName(e.Name).Name + ".dll");
                return File.Exists(path) ? Assembly.LoadFrom(path) : null;
            };
        }

        private Panel host;
        private Control viewer;
        private byte[] data;
        private IntPtr parent;
        private Rectangle bounds;
        private object site;

        public DwgPreviewHandler()
        {
            Ui.Run("Create", delegate
            {
                host = new Panel();
                host.BackColor = Color.FromArgb(32, 36, 42);
                IntPtr force = host.Handle;
            });
        }

        public void Initialize(IStream stream, uint grfMode)
        {
            // The stream is read on the calling thread, which owns it.
            Log.Write("Initialize");
            try
            {
                using (MemoryStream ms = new MemoryStream())
                {
                    byte[] buffer = new byte[65536];
                    IntPtr readPtr = Marshal.AllocHGlobal(4);
                    try
                    {
                        while (true)
                        {
                            stream.Read(buffer, buffer.Length, readPtr);
                            int read = Marshal.ReadInt32(readPtr);
                            if (read <= 0) break;
                            ms.Write(buffer, 0, read);
                        }
                    }
                    finally { Marshal.FreeHGlobal(readPtr); }
                    data = ms.ToArray();
                }
                Log.Write("Initialize read " + data.Length + " bytes");
            }
            catch (Exception ex)
            {
                Log.Write("Initialize FAILED: " + ex);
                throw;
            }
        }

        public void SetWindow(IntPtr hwnd, ref RECT rect)
        {
            Rectangle area = rect.ToRectangle();
            Ui.Run("SetWindow " + area, delegate
            {
                parent = hwnd;
                bounds = area;
                Attach();
            });
        }

        public void SetRect(ref RECT rect)
        {
            Rectangle area = rect.ToRectangle();
            Ui.Run("SetRect " + area, delegate
            {
                bounds = area;
                Attach();
            });
        }

        private void Attach()
        {
            if (parent == IntPtr.Zero || host.IsDisposed) return;
            SetParent(host.Handle, parent);
            host.Bounds = bounds;
        }

        public void DoPreview()
        {
            Ui.Run("DoPreview", delegate
            {
                ClearViewer();
                host.Visible = true;
                Attach();
                host.CreateControl();
                try
                {
                    ShowViewer(data);
                }
                catch (Exception ex)
                {
                    Log.Write("Viewer FAILED: " + ex);
                    ClearViewer();
                    Label label = new Label();
                    label.ForeColor = Color.White;
                    label.TextAlign = ContentAlignment.MiddleCenter;
                    label.Dock = DockStyle.Fill;
                    label.Text = "Không mở được trình xem DWG:\r\n" + ex.Message;
                    viewer = label;
                    host.Controls.Add(label);
                }
            });
        }

        private void ShowViewer(byte[] bytes)
        {
            ViewerControl control = new ViewerControl(bytes, BaseDir);
            viewer = control;
            control.Dock = DockStyle.Fill;
            host.Controls.Add(control);
            control.Start();
        }

        private void ClearViewer()
        {
            if (viewer == null) return;
            host.Controls.Remove(viewer);
            viewer.Dispose();
            viewer = null;
        }

        public void Unload()
        {
            Ui.Run("Unload", delegate
            {
                ClearViewer();
                host.Visible = false;
                data = null;
            });
        }

        public void SetFocus()
        {
            Ui.Run("SetFocus", delegate { if (viewer != null) viewer.Focus(); });
        }

        public void QueryFocus(out IntPtr phwnd)
        {
            IntPtr focus = IntPtr.Zero;
            Ui.Run("QueryFocus", delegate { focus = GetFocus(); });
            phwnd = focus;
        }

        public uint TranslateAccelerator(ref MSG pmsg)
        {
            IPreviewHandlerFrame frame = site as IPreviewHandlerFrame;
            return frame != null ? frame.TranslateAccelerator(ref pmsg) : 1u; // S_FALSE
        }

        public void SetSite(object pUnkSite)
        {
            Log.Write("SetSite");
            site = pUnkSite;
        }

        public void GetSite(ref Guid riid, out object ppvSite) { ppvSite = site; }

        public void GetWindow(out IntPtr phwnd)
        {
            IntPtr handle = IntPtr.Zero;
            Ui.Run("GetWindow", delegate { handle = host.Handle; });
            phwnd = handle;
        }

        public void ContextSensitiveHelp(bool fEnterMode) { throw new NotImplementedException(); }
    }

    internal sealed class ViewerControl : UserControl
    {
        private const string HostName = "dwgpreview.local";
        private readonly WebView2 web = new WebView2();
        private readonly string baseDir;
        private byte[] data;

        public ViewerControl(byte[] bytes, string dir)
        {
            data = bytes;
            baseDir = dir;
            web.Dock = DockStyle.Fill;
            Controls.Add(web);
        }

        public async void Start()
        {
            try
            {
                // The native loader must match the bitness of the hosting prevhost.exe.
                string arch = Environment.GetEnvironmentVariable("PROCESSOR_ARCHITECTURE") ?? "AMD64";
                CoreWebView2Environment.SetLoaderDllFolderPath(Path.Combine(baseDir, arch.ToLowerInvariant()));
            }
            catch (InvalidOperationException) { /* loader already in use */ }

            try
            {
                string profile = Path.Combine(
                    Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                    "DwgPreview", "WebView2");
                Log.Write("WebView2 starting");
                CoreWebView2Environment env = await CoreWebView2Environment.CreateAsync(null, profile, null);
                if (IsDisposed) return;
                await web.EnsureCoreWebView2Async(env);
                if (IsDisposed) return;
                web.CoreWebView2.SetVirtualHostNameToFolderMapping(
                    HostName, Path.Combine(baseDir, "web"), CoreWebView2HostResourceAccessKind.Allow);
                web.CoreWebView2.WebMessageReceived += OnMessage;
                web.CoreWebView2.NewWindowRequested += delegate(object s, CoreWebView2NewWindowRequestedEventArgs a) { a.Handled = true; };
                web.CoreWebView2.ProcessFailed += delegate(object s, CoreWebView2ProcessFailedEventArgs a) { Log.Write("WebView2 process failed: " + a.ProcessFailedKind); };
                web.CoreWebView2.NavigationCompleted += delegate(object s, CoreWebView2NavigationCompletedEventArgs a) { Log.Write("Page loaded: " + a.IsSuccess + " " + a.WebErrorStatus); };
                web.CoreWebView2.Navigate("https://" + HostName + "/index.html");
            }
            catch (Exception ex)
            {
                Log.Write("WebView2 FAILED: " + ex);
                if (IsDisposed) return;
                Label label = new Label();
                label.Dock = DockStyle.Fill;
                label.ForeColor = Color.White;
                label.TextAlign = ContentAlignment.MiddleCenter;
                label.Text = "Không khởi tạo được WebView2:\r\n" + ex.Message;
                Controls.Clear();
                Controls.Add(label);
            }
        }

        private void OnMessage(object sender, CoreWebView2WebMessageReceivedEventArgs e)
        {
            string message = e.TryGetWebMessageAsString();
            if (message.StartsWith("log:")) Log.Write("Page: " + message.Substring(4));
            if (data == null || message != "ready") return;
            web.CoreWebView2.PostWebMessageAsString(Convert.ToBase64String(data));
            data = null;
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) web.Dispose();
            base.Dispose(disposing);
        }
    }
}
