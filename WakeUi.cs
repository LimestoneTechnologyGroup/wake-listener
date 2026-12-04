using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace WakeUi {
  /// <summary>
  /// The Limestone design system's tokens (limestone-design-system, tokens/tokens.css), ported in one place.
  /// Each colour names the CSS custom property it comes from. Light is the Signature theme (navy navigation,
  /// white working surface); dark is Dusk Neutral, the system's default dark. Both keep the navy-style
  /// navigation gradient for the button's header, the way the sidebar is drawn.
  /// </summary>
  public sealed class Ltg {
    static Color C(int rgb) { return Color.FromArgb(255, (rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255); }

    // ---- Brand: the same in every theme ----
    public static readonly Color Signal = C(0xff8200);        // --ltg-brand-signal: the one orange, used once (Start)
    public static readonly Color SignalHover = C(0xd96e00);   // --ltg-orange-hover
    public static readonly Color OnSignal = C(0x0a1b2c);      // --ltg-on-signal (navy-950)
    public static readonly Color DangerFill = C(0xaa293d);    // --ltg-danger-fill (Stop, Hang up, Decline)
    public static readonly Color DangerFillHover = C(0x8f2133); // --ltg-danger-fill-hover
    public static readonly Color OnDangerFill = C(0xffffff);  // --ltg-on-danger-fill
    public static readonly Color NavGlow = Color.FromArgb(41, 143, 185, 216);  // --ltg-nav-glow: rgb(143 185 216 / 0.16)
    public static readonly Color NavEdge = Color.FromArgb(15, 255, 255, 255);  // --ltg-nav-edge: rgb(255 255 255 / 0.06)

    // ---- The state's dot on the navigation header (dark surface in both themes), so the dark theme's
    // status colours (Dusk Neutral) are the ones that read on it. Used by WakeListener.ps1 for the state. ----
    public static readonly Color StateOk = C(0x99e0ba);       // --ltg-success (Dusk Neutral)
    public static readonly Color StateInfo = C(0xa1d1f4);     // --ltg-info (Dusk Neutral)
    public static readonly Color StateWarn = C(0xf8c885);     // --ltg-warning (Dusk Neutral)
    public static readonly Color StateBad = C(0xfcafb8);      // --ltg-danger (Dusk Neutral)
    public static readonly Color StateNeutral = C(0xbcbec0);  // --ltg-neutral (Dusk Neutral)

    // ---- Type (p.11): Segoe UI Variable / Segoe UI stands in for Sora on the desktop, at the scale's sizes (px) ----
    public const float SizeH3 = 17f;      // --ltg-size-h3: a dialog's title
    public const float SizeTitle = 15f;   // --ltg-size-nav: the name on the navigation header
    public const float SizeLabel = 14f;   // --ltg-size-label: section headings and button labels
    public const float SizeBody = 14f;    // --ltg-size-body (compact density): rows
    public const float SizeMeta = 13f;    // --ltg-size-meta: status, times, badges (the 13px floor)

    // ---- Shape and metrics (p.12) ----
    public const float RadiusControl = 8f;   // --ltg-radius-control: buttons, the banner
    public const float RadiusDialog = 14f;   // --ltg-radius-dialog: the floating panel
    public const float BadgeDot = 8f;        // --ltg-badge-dot

    // ---- Theme colours ----
    public Color NavTop, NavBottom, NavText, NavTextSecondary, NavIcon, NavDivider, NavHover;
    public Color Surface, Subtle, Hover, Divider, ControlStrong, Text, TextSecondary, Heading, Link;
    public Color Action, ActionHover, OnAction;
    // On the working surface: the primary button, the ticked box, the selected row, focus and disabled.
    public Color Primary, PrimaryHover, OnPrimary, Check, OnCheck, Selected, ControlBorder, Focus, Disabled, DisabledText, DisabledBorder;
    public Color Ok, OkSurface, Warn, WarnSurface, Bad, BadSurface, Info, InfoSurface, Neutral, NeutralSurface;
    public int ShadowAlpha;
    public bool Dark;

    /// <summary>Signature (light): tokens.css :root.</summary>
    public static readonly Ltg Light = new Ltg {
      NavTop = C(0x133456), NavBottom = C(0x0a1b2c),          // --ltg-nav-top / --ltg-nav-bottom: the sidebar gradient
      NavText = C(0xffffff), NavTextSecondary = C(0xc4d2de),  // --ltg-nav-text / --ltg-nav-text-secondary
      NavIcon = C(0x8fb9d8), NavDivider = C(0x2a4a68), NavHover = C(0x1b3f63), // --ltg-nav-icon / -divider / -hover
      Surface = C(0xffffff), Subtle = C(0xf0f4f7), Hover = C(0xe8eef3), // --ltg-surface / --ltg-subtle / --ltg-hover
      Divider = C(0xdfe5ea), ControlStrong = C(0x2a5985),     // --ltg-divider / --ltg-control-strong
      Text = C(0x183149), TextSecondary = C(0x526573), Heading = C(0x102b46), Link = C(0x245c80), // --ltg-text / -text-secondary / --ltg-heading / --ltg-link
      Action = C(0x8fb9d8), ActionHover = C(0xa8d1ef), OnAction = C(0x0a1b2c), // on the navy: --ltg-soft-blue, --ltg-nav-focus, --ltg-navy-950
      Ok = C(0x206446), OkSurface = C(0xedf8f1),              // --ltg-success / --ltg-success-surface
      Warn = C(0x854700), WarnSurface = C(0xfff3e4),          // --ltg-warning / --ltg-warning-surface
      Bad = C(0xaa293d), BadSurface = C(0xfff0f2),            // --ltg-danger / --ltg-danger-surface
      Info = C(0x245c80), InfoSurface = C(0xedf3f7),          // --ltg-info / --ltg-info-surface
      Neutral = C(0x536674), NeutralSurface = C(0xedf3f7),    // --ltg-neutral / --ltg-neutral-surface
      Primary = C(0x102b46), PrimaryHover = C(0x1b3f63), OnPrimary = C(0xffffff), // --ltg-action / -hover / --ltg-on-action
      Check = C(0x102b46), OnCheck = C(0xffffff), Selected = C(0xe3eef6),   // a ticked box in the action colour; --ltg-selected
      ControlBorder = C(0x718393), Focus = C(0x245c80),                     // --ltg-control-border / --ltg-focus
      Disabled = C(0xedf3f7), DisabledText = C(0x6b7c89), DisabledBorder = C(0xd4dee6), // --ltg-disabled / -text / -border
      ShadowAlpha = 4, Dark = false                           // --ltg-shadow-pop: 0 12px 32px -12px rgb(16 43 70 / 0.28)
    };
    /// <summary>Dusk Neutral (dark): tokens.css [data-dark-theme="dusk-neutral"].</summary>
    public static readonly Ltg DuskNeutral = new Ltg {
      NavTop = C(0x222326), NavBottom = C(0x17181b),          // --ltg-nav-top / --ltg-nav-bottom
      NavText = C(0xffffff), NavTextSecondary = C(0xc5c7ca),  // --ltg-nav-text / --ltg-nav-text-secondary
      NavIcon = C(0x90c5e9), NavDivider = C(0x36373b), NavHover = C(0x2f3033), // --ltg-nav-icon / -divider / -hover
      Surface = C(0x252629), Subtle = C(0x2c2d30), Hover = C(0x333437), // --ltg-surface / --ltg-subtle / --ltg-hover
      Divider = C(0x3a3b3f), ControlStrong = C(0xc8cbcd),     // --ltg-divider / --ltg-control-strong
      Text = C(0xd7d9dc), TextSecondary = C(0xafb1b3), Heading = C(0xe6e8ea), Link = C(0xa0d2f3), // --ltg-text / -text-secondary / --ltg-heading / --ltg-link
      Action = C(0x90c5e9), ActionHover = C(0xa3d9fd), OnAction = C(0x0a2230), // --ltg-action / -hover / --ltg-on-action
      Ok = C(0x99e0ba), OkSurface = C(0x1f392b),              // --ltg-success / --ltg-success-surface
      Warn = C(0xf8c885), WarnSurface = C(0x402f1b),          // --ltg-warning / --ltg-warning-surface
      Bad = C(0xfcafb8), BadSurface = C(0x442a2e),            // --ltg-danger / --ltg-danger-surface
      Info = C(0xa1d1f4), InfoSurface = C(0x213848),          // --ltg-info / --ltg-info-surface
      Neutral = C(0xbcbec0), NeutralSurface = C(0x2e2f32),    // --ltg-neutral / --ltg-neutral-surface
      Primary = C(0x90c5e9), PrimaryHover = C(0xa3d9fd), OnPrimary = C(0x0a2230), // --ltg-action / -hover / --ltg-on-action
      Check = C(0x90c5e9), OnCheck = C(0x0a2230), Selected = C(0x363f48),   // a ticked box in the action colour; --ltg-selected
      ControlBorder = C(0x8a8c8f), Focus = C(0xa0d2f3),                     // --ltg-control-border / --ltg-focus
      Disabled = C(0x2c2d30), DisabledText = C(0x96989b), DisabledBorder = C(0x404145), // --ltg-disabled / -text / -border
      ShadowAlpha = 6, Dark = true                           // --ltg-shadow-pop (dark): 0 12px 32px -12px rgb(0 0 0 / 0.7)
    };

    /// <summary>The Appearance choice from the tray menu: "system" (follow Windows), "light" or "dark".</summary>
    public static string Choice = "system";
    /// <summary>The Appearance choice, or with System, Windows' app setting (Settings > Personalization > Colors):
    /// light, or Dusk Neutral when apps are dark. Forms check it every few seconds, so a change shows at once.</summary>
    public static Ltg Current() {
      if (Choice == "light") return Light;
      if (Choice == "dark") return DuskNeutral;
      try {
        using (var k = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(@"Software\Microsoft\Windows\CurrentVersion\Themes\Personalize")) {
          var v = k == null ? null : k.GetValue("AppsUseLightTheme");
          if (v is int && (int)v == 0) return DuskNeutral;
        }
      } catch { }
      return Light;
    }

    static string regular, semibold;
    /// <summary>Segoe UI Variable (Windows 11) when it's there, else Segoe UI.</summary>
    public static Font Font(float px, bool strong, float scale) {
      if (regular == null) {
        regular = Has("Segoe UI Variable Text") ? "Segoe UI Variable Text" : "Segoe UI";
        semibold = Has("Segoe UI Variable Text Semibold") ? "Segoe UI Variable Text Semibold" : "Segoe UI Semibold";
      }
      return new Font(strong ? semibold : regular, px * scale, GraphicsUnit.Pixel);
    }
    static bool Has(string family) {
      try { using (var f = new FontFamily(family)) return f.Name == family; } catch { return false; }
    }
  }

  /// <summary>
  /// The floating Smokey button: a rounded panel drawn into a per-pixel-alpha
  /// (layered) window, so its edges are smooth, it has a soft shadow and it never flickers. It only
  /// redraws when what it shows changes (or the pointer moves onto another button). Drawn with the
  /// Limestone design system's tokens (class Ltg): the navigation gradient for the header, the working
  /// surface for the list, the orange signal once (Start), status as a word and a shape.
  /// What you do with it comes out as
  /// events: "start", "stop", "front", "activity", "menu", "moved|x,y",
  /// "expanded|1" or "expanded|0" (the arrow opens and closes the larger view),
  /// "notice" (the notice banner at the bottom was clicked: install or retry an update, or join the meeting that's on),
  /// "mute" (the microphone button, shown only during a call), "hide" (the x),
  /// "restore" (the small chip it becomes when hidden during a call was clicked), "answer" and "decline"
  /// (the buttons while a meeting call rings), "video" (the camera button: start a video call). The window button (during a call)
  /// sends "front", as a click on the button itself does: Smokey's window shown, or tucked away.
  /// The state is a word and a shape (never colour alone): circle Sleeping,
  /// circle in a ring On a call, ring Connecting/Starting/Setting up, two bars
  /// Paused, triangle with "!" a problem, down arrow Updating, crossed-out microphone Muted, a dot with
  /// sound waves Ringing (a meeting call: Answer and Decline buttons instead of Start).
  /// </summary>
  public class Pill : Form {
    public readonly ConcurrentQueue<string> Clicks = new ConcurrentQueue<string>();
    string title = "Smokey", status = "Starting", info = "", action = "", details = "";
    /// <summary>Showing the larger view: each detail on its own line.</summary>
    public bool Expanded;
    Color dot = Ltg.StateWarn;
    int level = -1;
    float scale = 1f;
    // The larger view's links (a line "words<tab>https://..." shows the words and a "Join" to click).
    readonly List<KeyValuePair<Rectangle, string>> links = new List<KeyValuePair<Rectangle, string>>();
    // 6.23: a line "words<tab>join<tab>https://..." (join may be empty) opens that to-do, list or meeting on a click
    // anywhere on its row: a hand pointer and a lighter row show it can be clicked.
    readonly List<KeyValuePair<Rectangle, string>> rowLinks = new List<KeyValuePair<Rectangle, string>>();
    Rectangle answerBox = Rectangle.Empty, declineBox = Rectangle.Empty, videoBox = Rectangle.Empty;
    string ringing = "";
    bool videoShown;
    Rectangle actionBox = Rectangle.Empty, arrowBox = Rectangle.Empty, noticeBox = Rectangle.Empty, micBox = Rectangle.Empty, closeBox = Rectangle.Empty, windowBox = Rectangle.Empty;
    // The panel itself, inside the shadow's margin: clicks outside it (on the shadow) do nothing.
    Rectangle bodyBox = Rectangle.Empty;
    Rectangle hover = Rectangle.Empty;
    bool micShown, muted, mini;
    readonly ToolTip tip = new ToolTip { InitialDelay = 400, ShowAlways = true };
    string tipText = "";
    string shape = "ring", notice = "", noticeKind = "";
    Ltg t = Ltg.Light;
    readonly Timer themeCheck = new Timer { Interval = 4000 };
    /// <summary>The running version, drawn small after the status word.</summary>
    public string Version = "";
    /// <summary>Draw with this theme instead of following Windows (for previews): "light", "dark" or "" (follow).</summary>
    public string Theme = "";
    Point downAt; bool dragging, down;

    [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr hwnd, IntPtr hdcDst, ref Point pptDst, ref Size psize, IntPtr hdcSrc, ref Point pptSrc, int crKey, ref Blend pblend, int dwFlags);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr hWnd);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr hWnd, IntPtr hDC);
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr hDC);
    [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr hdc);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr hDC, IntPtr hObject);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr hObject);
    [StructLayout(LayoutKind.Sequential, Pack = 1)] struct Blend { public byte Op, Flags, Alpha, Format; }

    public Pill() {
      FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; TopMost = true; StartPosition = FormStartPosition.Manual;
      using (var g = CreateGraphics()) scale = g.DpiX / 96f;
      // Windows switched between light and dark apps: redraw in the other theme.
      themeCheck.Tick += (s, e) => { if (Visible && Theme.Length == 0 && Ltg.Current() != t) Render(); };
      themeCheck.Start();
    }
    protected override CreateParams CreateParams {
      get { var cp = base.CreateParams; cp.ExStyle |= 0x00080000 /* layered */ | 0x00000080 /* tool window */ | 0x08000000 /* no activate */; return cp; }
    }
    protected override bool ShowWithoutActivation { get { return true; } }

    /// <summary>What it shows. Redraws only when something changed.</summary>
    /// <param name="details">The larger view's lines, one per line; a line starting "#" is a heading.</param>
    public void Display(string status, Color dot, string info, string action, int level, string details) {
      Display(status, dot, info, action, level, details, shape);
    }
    /// <param name="shape">circle, oncall, ring, pause, warning or updating.</param>
    public void Display(string status, Color dot, string info, string action, int level, string details, string shape) {
      details = details ?? ""; shape = shape ?? "ring";
      if (status == this.status && dot == this.dot && info == this.info && action == this.action && level == this.level && details == this.details && shape == this.shape && Visible) return;
      this.status = status; this.dot = dot; this.info = info ?? ""; this.action = action ?? ""; this.level = level; this.details = details; this.shape = shape;
      Render();
    }
    /// <summary>A banner along the bottom that stays until cleared: kind "update" (click installs), "updating",
    /// "updated", "failed" (click retries), "alert" (a SmokeMonitor incident), "meeting" (click joins) or "" for a plain note.</summary>
    public void SetNotice(string text, string kind) {
      text = text ?? ""; kind = kind ?? "";
      if (text == notice && kind == noticeKind) return;
      notice = text; noticeKind = kind;
      if (Visible) Render();
    }
    /// <summary>During a call: show the microphone button (crossed out while muted). Mini: the small
    /// chip it becomes when hidden during a call (the way back), with the state word and the microphone button.</summary>
    public void SetCall(bool micShown, bool muted, bool mini) {
      if (micShown == this.micShown && muted == this.muted && mini == this.mini) return;
      this.micShown = micShown; this.muted = muted; this.mini = mini;
      AccessibleName = mini ? "Smokey, " + status + ". Click to show the floating button." : "Smokey, " + status;
      if (Visible) Render();
    }
    /// <summary>A meeting call ringing: who's calling (shown as the state, with Answer and Decline), or "" when it stops.</summary>
    public void SetRing(string caller) {
      caller = caller ?? "";
      if (caller == ringing) return;
      ringing = caller;
      AccessibleName = caller.Length > 0 ? "Smokey: " + caller + " is calling. Answer or Decline." : "Smokey, " + status;
      if (Visible) Render();
    }
    /// <summary>The camera button (start a video call): shown unless a call rings or a meeting is open.</summary>
    public void SetVideo(bool shown) {
      if (shown == videoShown) return;
      videoShown = shown;
      if (Visible) Render();
    }
    public bool VideoShown { get { return videoShown; } }
    public string Ringing { get { return ringing; } }
    public bool Mini { get { return mini; } }
    public bool Muted { get { return muted; } }
    public string Notice { get { return notice; } }
    public string NoticeKind { get { return noticeKind; } }

    int S(float v) { return (int)Math.Round(v * scale); }
    float F(float v) { return v * scale; }

    // ---- Drawing helpers ----

    // The state's shape, in the dot's colour, centred on (cx, cy). The navy-950 marks cut into it read on any state colour.
    void DrawShape(Graphics g, string kind, Color c, float cx, float cy) {
      float r = F(6);
      using (var b = new SolidBrush(c))
      using (var pen = new Pen(c, Math.Max(2f, 2.2f * scale))) {
        switch (kind) {
          case "circle": g.FillEllipse(b, cx - r, cy - r, 2 * r, 2 * r); break;
          case "oncall": g.FillEllipse(b, cx - r * 0.6f, cy - r * 0.6f, 1.2f * r, 1.2f * r); g.DrawEllipse(pen, cx - r - F(1), cy - r - F(1), 2 * r + F(2), 2 * r + F(2)); break;
          case "pause":
            using (var p1 = Round(new RectangleF(cx - r * 0.85f, cy - r, r * 0.6f, 2 * r), F(1.2f))) g.FillPath(b, p1);
            using (var p2 = Round(new RectangleF(cx + r * 0.25f, cy - r, r * 0.6f, 2 * r), F(1.2f))) g.FillPath(b, p2);
            break;
          case "warning":
            g.FillPolygon(b, new[] { new PointF(cx, cy - r - F(1)), new PointF(cx + r + F(1), cy + r), new PointF(cx - r - F(1), cy + r) });
            using (var mark = new Pen(Ltg.OnSignal, Math.Max(1.5f, 1.8f * scale))) { g.DrawLine(mark, cx, cy - r * 0.35f, cx, cy + r * 0.25f); g.DrawLine(mark, cx, cy + r * 0.55f, cx, cy + r * 0.7f); }
            break;
          case "updating":
            pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round;
            g.DrawLine(pen, cx, cy - r, cx, cy + r * 0.6f);
            g.DrawLines(pen, new[] { new PointF(cx - r * 0.7f, cy), new PointF(cx, cy + r * 0.75f), new PointF(cx + r * 0.7f, cy) });
            break;
          case "muted": DrawMic(g, cx, cy, r, c, true); break;
          case "ringing":
            g.FillEllipse(b, cx - r * 0.55f, cy - r * 0.55f, 1.1f * r, 1.1f * r);
            pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round;
            g.DrawArc(pen, cx - r * 1.05f, cy - r * 1.05f, 2.1f * r, 2.1f * r, -50, 100);
            g.DrawArc(pen, cx - r * 1.05f, cy - r * 1.05f, 2.1f * r, 2.1f * r, 130, 100);
            break;
          default: g.DrawEllipse(pen, cx - r + F(1), cy - r + F(1), 2 * r - F(2), 2 * r - F(2)); break;  // ring
        }
      }
    }

    // A microphone, crossed out when slashed (the gap in the header's colour).
    void DrawMic(Graphics g, float cx, float cy, float r, Color c, bool slashed) {
      using (var b = new SolidBrush(c))
      using (var pen = new Pen(c, Math.Max(1.5f, 1.7f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round }) {
        using (var body = Round(new RectangleF(cx - r * 0.38f, cy - r, r * 0.76f, r * 1.25f), r * 0.38f)) g.FillPath(b, body);
        g.DrawArc(pen, cx - r * 0.7f, cy - r * 0.55f, r * 1.4f, r * 1.2f, 0, 180);
        g.DrawLine(pen, cx, cy + r * 0.65f, cx, cy + r);
        g.DrawLine(pen, cx - r * 0.4f, cy + r, cx + r * 0.4f, cy + r);
        if (slashed) {
          using (var gap = new Pen(t.NavTop, Math.Max(3.5f, 4f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round }) g.DrawLine(gap, cx - r * 0.95f, cy - r * 0.95f, cx + r * 0.95f, cy + r * 0.95f);
          g.DrawLine(pen, cx - r * 0.95f, cy - r * 0.95f, cx + r * 0.95f, cy + r * 0.95f);
        }
      }
    }

    // A quiet icon button on the navigation header: a rounded square (control radius), a touch lighter on hover.
    void IconButton(Graphics g, Rectangle box, bool quiet) {
      int a = hover == box ? 46 : quiet ? 0 : 24;
      if (a > 0) using (var p = Round(box, F(Ltg.RadiusControl))) using (var b = new SolidBrush(Color.FromArgb(a, 255, 255, 255))) g.FillPath(b, p);
    }
    // The round microphone button: filled in the warning colour and crossed out while muted.
    void DrawMicButton(Graphics g, Rectangle box) {
      if (muted) using (var p = Round(box, F(Ltg.RadiusControl))) using (var fill = new SolidBrush(Ltg.StateWarn)) g.FillPath(fill, p);
      else IconButton(g, box, false);
      var c = muted ? Ltg.OnSignal : t.NavText;
      float cx = box.X + box.Width / 2f, cy = box.Y + box.Height / 2f, r = box.Width * 0.27f;
      using (var b = new SolidBrush(c))
      using (var pen = new Pen(c, Math.Max(1.5f, 1.6f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round }) {
        using (var body = Round(new RectangleF(cx - r * 0.38f, cy - r, r * 0.76f, r * 1.25f), r * 0.38f)) g.FillPath(b, body);
        g.DrawArc(pen, cx - r * 0.7f, cy - r * 0.55f, r * 1.4f, r * 1.2f, 0, 180);
        g.DrawLine(pen, cx, cy + r * 0.65f, cx, cy + r);
        if (muted) {
          using (var gap = new Pen(Ltg.StateWarn, Math.Max(3.5f, 4f * scale)) { StartCap = LineCap.Round }) g.DrawLine(gap, cx - r, cy - r, cx + r, cy + r);
          g.DrawLine(pen, cx - r, cy - r, cx + r, cy + r);
        }
      }
    }
    // A text button: signal (orange, once), danger, or action (soft blue on the navy). Words on every button.
    Rectangle TextButton(Graphics g, Font f, string words, int right, int y, string kind) {
      var size = g.MeasureString(words, f);
      var box = new Rectangle(right - (int)size.Width - S(24), y, (int)size.Width + S(24), S(30));
      bool on = hover == box;
      Color fill, fg;
      switch (kind) {
        case "signal": fill = on ? Ltg.SignalHover : Ltg.Signal; fg = Ltg.OnSignal; break;
        case "danger": fill = on ? Ltg.DangerFillHover : Ltg.DangerFill; fg = Ltg.OnDangerFill; break;
        default: fill = on ? t.ActionHover : t.Action; fg = t.OnAction; break;
      }
      using (var p = Round(box, F(Ltg.RadiusControl))) {
        using (var b = new SolidBrush(fill)) g.FillPath(b, p);
        // --ltg-sheen: a quiet light from the top, as the system's buttons have.
        using (var sheen = new LinearGradientBrush(new Rectangle(box.X, box.Y - 1, box.Width, box.Height + 2), Color.FromArgb(31, 255, 255, 255), Color.FromArgb(0, 255, 255, 255), 90f)) g.FillPath(sheen, p);
      }
      using (var b = new SolidBrush(fg)) g.DrawString(words, f, b, box.X + (box.Width - size.Width) / 2f, box.Y + (box.Height - size.Height) / 2f);
      return box;
    }
    // A tone's glyph (status as shape, never colour alone): ok a ticked circle, warn a triangle, bad a diamond,
    // info a ringed dot, neutral a small dot, todo an open circle.
    void Glyph(Graphics g, string tone, float cx, float cy) {
      float r = F(4.5f);
      Color c = ToneColor(tone);
      using (var b = new SolidBrush(c))
      using (var pen = new Pen(c, Math.Max(1.4f, 1.5f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round }) {
        switch (tone) {
          case "ok":
            g.FillEllipse(b, cx - r, cy - r, 2 * r, 2 * r);
            using (var tick = new Pen(t.Surface, Math.Max(1.3f, 1.4f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round })
              g.DrawLines(tick, new[] { new PointF(cx - r * 0.5f, cy), new PointF(cx - r * 0.1f, cy + r * 0.42f), new PointF(cx + r * 0.55f, cy - r * 0.4f) });
            break;
          case "warn": case "late":
            g.FillPolygon(b, new[] { new PointF(cx, cy - r * 1.1f), new PointF(cx + r * 1.1f, cy + r * 0.85f), new PointF(cx - r * 1.1f, cy + r * 0.85f) });
            break;
          case "bad": g.FillPolygon(b, new[] { new PointF(cx, cy - r * 1.1f), new PointF(cx + r * 1.1f, cy), new PointF(cx, cy + r * 1.1f), new PointF(cx - r * 1.1f, cy) }); break;
          case "info": g.DrawEllipse(pen, cx - r, cy - r, 2 * r, 2 * r); g.FillEllipse(b, cx - r * 0.4f, cy - r * 0.4f, r * 0.8f, r * 0.8f); break;
          case "todo": g.DrawEllipse(pen, cx - r * 0.85f, cy - r * 0.85f, 1.7f * r, 1.7f * r); break;
          case "todo-late": using (var wp = new Pen(t.Warn, Math.Max(1.6f, 1.8f * scale))) g.DrawEllipse(wp, cx - r * 0.85f, cy - r * 0.85f, 1.7f * r, 1.7f * r); break;
          default: g.FillEllipse(b, cx - r * 0.5f, cy - r * 0.5f, r, r); break;
        }
      }
    }
    Color ToneColor(string tone) {
      switch (tone) { case "ok": return t.Ok; case "warn": case "late": return t.Warn; case "bad": return t.Bad; case "info": return t.Info; default: return t.TextSecondary; }
    }
    Color ToneSurface(string tone) {
      switch (tone) { case "ok": return t.OkSurface; case "warn": case "late": return t.WarnSurface; case "bad": return t.BadSurface; case "info": return t.InfoSurface; default: return t.NeutralSurface; }
    }
    // A StatusBadge: a tinted pill with the tone's dot and a word. Right-aligned at `right`; returns its left edge.
    int Badge(Graphics g, Font f, string words, string tone, int right, float cy) {
      var size = g.MeasureString(words, f);
      int w = (int)size.Width + S(Ltg.BadgeDot) + S(14), h = S(20);
      var box = new Rectangle(right - w, (int)(cy - h / 2f), w, h);
      using (var p = Round(box, h / 2f)) using (var b = new SolidBrush(ToneSurface(tone))) g.FillPath(b, p);
      using (var b = new SolidBrush(ToneColor(tone))) {
        float d = F(Ltg.BadgeDot) * 0.75f;
        g.FillEllipse(b, box.X + S(7), cy - d / 2, d, d);
        g.DrawString(words, f, b, box.X + S(7) + d + S(3), cy - size.Height / 2f);
      }
      return box.X;
    }

    // ---- The larger view's rows ----

    class Row { public string Kind = "", Text = "", Extra = "", Url = "", Open = "", Tone = ""; public bool Late; public int H; }
    static readonly string[] Quiet = { "Nothing", "No orders", "None yet", "Checking", "Reading your day", "Choose what to show", "All clear" };

    // Each line of the details as a row: a heading in sentence case ("Due today · 7 · 3 late"), a to-do with a
    // Late badge instead of "(late)", a meeting with its time and a Join button, a SmokeMonitor item with its tone.
    List<Row> Rows(string[] lines) {
      var rows = new List<Row>(); string section = "";
      foreach (var raw in lines) {
        var r = new Row();
        if (raw.StartsWith("#")) {
          var hp = raw.Substring(1).Split('\t');
          var h = hp[0].Trim();
          if (hp.Length > 2 && hp[2].Trim().StartsWith("https://", StringComparison.OrdinalIgnoreCase)) r.Open = hp[2].Trim();
          section = h.StartsWith("SmokeMonitor", StringComparison.OrdinalIgnoreCase) ? "monitor"
            : h.StartsWith("Meetings on now", StringComparison.OrdinalIgnoreCase) ? "live"
            : h.IndexOf("meetings", StringComparison.OrdinalIgnoreCase) >= 0 ? "meetings"
            : h.StartsWith("High priority", StringComparison.OrdinalIgnoreCase) || h.StartsWith("Due today", StringComparison.OrdinalIgnoreCase) ? "todo" : "";
          // "Due today (7, 3 late)" becomes "Due today · 7 · 3 late".
          int open = h.LastIndexOf(" (");
          if (open > 0 && h.EndsWith(")")) h = h.Substring(0, open) + " · " + h.Substring(open + 2, h.Length - open - 3).Replace(", ", " · ");
          r.Kind = "head"; r.Text = h; r.H = rows.Count == 0 ? S(28) : S(35);
          rows.Add(r); continue;
        }
        var parts = raw.Split('\t');
        string text = parts[0], url = parts.Length > 1 ? parts[1].Trim() : "", openUrl = parts.Length > 2 ? parts[2].Trim() : "";
        r.Url = url.StartsWith("https://", StringComparison.OrdinalIgnoreCase) ? url : "";
        r.Open = openUrl.StartsWith("https://", StringComparison.OrdinalIgnoreCase) ? openUrl : "";
        r.H = S(25); r.Kind = "item";
        if (text.EndsWith(" (late)")) { r.Late = true; text = text.Substring(0, text.Length - 7); }
        bool quiet = false;
        foreach (var q in Quiet) if (text.StartsWith(q, StringComparison.OrdinalIgnoreCase)) quiet = true;
        if (text.StartsWith("...and ") || text.StartsWith("…and ") || (text.StartsWith("and ") && text.EndsWith(" more"))) { r.Kind = "more"; text = text.TrimStart('.', '…'); text = "…" + text; }
        else if (section == "monitor") {
          if (text.StartsWith("All clear")) r.Tone = "ok";
          else if (text.StartsWith("Warning: ") || text.StartsWith("Couldn't check")) { r.Tone = "warn"; if (text.StartsWith("Warning: ")) { r.Extra = "Warning"; text = text.Substring(9); } }
          else {
            int colon = text.IndexOf(": ");
            if (colon > 0 && colon < 16) {
              r.Extra = text.Substring(0, colon); text = text.Substring(colon + 2);
              var sev = r.Extra.ToLowerInvariant();
              r.Tone = sev.Contains("minor") || sev.Contains("low") || sev.Contains("warn") ? "warn" : "bad";
            } else r.Tone = "bad";
          }
        }
        else if (quiet) r.Kind = "quiet";
        else if (section == "meetings") {
          int gap = text.IndexOf("  ");
          if (gap > 0) { r.Extra = text.Substring(0, gap); text = text.Substring(gap + 2).Trim(); }
          r.Kind = "meeting"; r.Tone = r.Extra == "Now" ? "info" : "";
        }
        else if (section == "live") r.Tone = "info";
        else if (section == "todo") r.Tone = "todo";
        r.Text = text;
        rows.Add(r);
      }
      return rows;
    }

    // ---- Rendering ----

    void Shadow(Graphics g, Rectangle body, float radius) {
      // --ltg-shadow-pop as stacked soft layers: darkest just under the panel, fading out over its margin.
      int n = S(16);
      for (int i = n; i >= 1; i--) {
        var r = new RectangleF(body.X - i * 0.75f, body.Y - i * 0.5f + F(5), body.Width + i * 1.5f, body.Height + i * 1.1f);
        using (var p = Round(r, radius + i * 0.6f)) using (var b = new SolidBrush(Color.FromArgb(t.ShadowAlpha, 0, 0, 0))) g.FillPath(b, p);
      }
    }
    // The navigation gradient (the sidebar's) with its soft-blue glow at the top left and the light top edge.
    void NavFill(Graphics g, GraphicsPath clip, Rectangle area) {
      using (var fill = new LinearGradientBrush(new Rectangle(area.X, area.Y - 1, area.Width, area.Height + 2), t.NavTop, t.NavBottom, 90f)) g.FillPath(fill, clip);
      var state = g.Save();
      g.SetClip(clip, CombineMode.Intersect);
      using (var glowPath = new GraphicsPath()) {
        var gr = new RectangleF(area.X - F(60), area.Y - F(70), F(200), F(150));
        glowPath.AddEllipse(gr);
        using (var glow = new PathGradientBrush(glowPath) { CenterColor = Ltg.NavGlow, SurroundColors = new[] { Color.FromArgb(0, Ltg.NavGlow) } }) g.FillEllipse(glow, gr);
      }
      using (var edge = new Pen(Ltg.NavEdge, Math.Max(1, scale))) g.DrawLine(edge, area.X + F(10), area.Y + 0.5f, area.Right - F(10), area.Y + 0.5f);
      g.Restore(state);
    }

    // The small chip it becomes when hidden during a call: the state and the microphone button. Click it to show the button again.
    void RenderMini() {
      int ml = S(14), mt = S(10), mb = S(20);
      int bw = S(184), bh = S(48);
      int w = bw + 2 * ml, h = bh + mt + mb;
      using (var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb))
      using (var g = Graphics.FromImage(bmp)) {
        g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        g.Clear(Color.Transparent);
        bodyBox = new Rectangle(ml, mt, bw, bh);
        Shadow(g, bodyBox, bh / 2f);
        using (var path = Round(new RectangleF(bodyBox.X, bodyBox.Y, bodyBox.Width, bodyBox.Height), bh / 2f)) NavFill(g, path, bodyBox);
        DrawStateDot(g, bodyBox.X + S(24), bodyBox.Y + bh / 2f);
        using (var tf = Ltg.Font(Ltg.SizeLabel, true, scale))
        using (var sf = Ltg.Font(Ltg.SizeMeta, false, scale))
        using (var tb = new SolidBrush(t.NavText))
        using (var dim = new SolidBrush(t.NavTextSecondary)) {
          var one = new StringFormat { Trimming = StringTrimming.EllipsisCharacter, FormatFlags = StringFormatFlags.NoWrap };
          g.DrawString(title, tf, tb, bodyBox.X + S(42), bodyBox.Y + S(5));
          g.DrawString(status, sf, dim, new RectangleF(bodyBox.X + S(42), bodyBox.Y + S(24), bw - S(90), S(19)), one);
        }
        micBox = micShown ? new Rectangle(bodyBox.Right - S(42), bodyBox.Y + S(10), S(28), S(28)) : Rectangle.Empty;
        if (micShown) DrawMicButton(g, micBox);
        actionBox = arrowBox = noticeBox = closeBox = windowBox = answerBox = declineBox = videoBox = Rectangle.Empty;
        links.Clear();
        Apply(bmp);
      }
    }

    // The state: its shape in its colour, on a soft halo.
    void DrawStateDot(Graphics g, float cx, float cy) {
      using (var halo = new SolidBrush(Color.FromArgb(48, dot))) g.FillEllipse(halo, cx - F(11), cy - F(11), F(22), F(22));
      DrawShape(g, shape, dot, cx, cy);
    }

    public void Render() {
      if (!IsHandleCreated) CreateHandle();
      t = Theme == "dark" ? Ltg.DuskNeutral : Theme == "light" ? Ltg.Light : Ltg.Current();
      if (mini && ringing.Length == 0) { RenderMini(); return; }
      // Drawn in pixels at the screen's DPI, so it's sharp on a scaled display.
      var lines = Expanded ? details.Split(new[] { '\n' }, StringSplitOptions.RemoveEmptyEntries) : new string[0];
      var rows = Rows(lines);
      bool showInfo = !Expanded && info.Length > 0;
      // The shadow's margin around the panel.
      int ml = S(14), mt = S(10), mb = S(22);
      // Room for the x, and for the microphone button during a call.
      int bw = S((Expanded ? 344 : showInfo ? 282 : 252) + 34 + (micShown ? 68 : 0) + (ringing.Length > 0 ? 150 : 0) + (videoShown && ringing.Length == 0 ? 34 : 0));
      int head = S(54), infoH = showInfo ? S(22) : 0;
      int listH = 0;
      foreach (var r in rows) listH += r.H;
      if (rows.Count > 0) listH += S(10) + S(8);  // the list's top and bottom padding
      int pad = S(14);
      // The banner wraps to a second or third line rather than cutting off what it says.
      int noticeH = 0;
      if (notice.Length > 0)
        using (var nf = Ltg.Font(Ltg.SizeLabel, false, scale))
        using (var nfs = Ltg.Font(Ltg.SizeLabel, true, scale))
        using (var tmp = new Bitmap(1, 1)) using (var mg = Graphics.FromImage(tmp)) {
          mg.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
          bool clickable = noticeKind == "update" || noticeKind == "failed" || noticeKind == "meeting";
          float textW = bw - S(20) - S(32) - (clickable ? S(26) : S(12));
          int lineH = (int)Math.Ceiling(nf.GetHeight(mg));
          noticeH = Math.Min(3, NoticeLines(mg, nf, nfs, textW)) * lineH + S(18) + S(10);  // the banner and its margin
        }
      int surfaceH = listH + noticeH + (noticeH > 0 && rows.Count == 0 ? S(0) : 0);
      int bh = head + infoH + surfaceH;
      int w = bw + 2 * ml, h = bh + mt + mb;
      using (var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb))
      using (var g = Graphics.FromImage(bmp)) {
        g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        g.Clear(Color.Transparent);
        bodyBox = new Rectangle(ml, mt, bw, bh);
        float radius = F(Ltg.RadiusDialog);
        Shadow(g, bodyBox, radius);
        var navArea = new Rectangle(bodyBox.X, bodyBox.Y, bw, head + infoH);
        using (var path = Round(new RectangleF(bodyBox.X, bodyBox.Y, bw, bh), radius)) {
          // The working surface under everything, then the navigation header over its top.
          using (var sb = new SolidBrush(t.Surface)) g.FillPath(sb, path);
          var st = g.Save();
          g.SetClip(new Rectangle(navArea.X, navArea.Y, navArea.Width, navArea.Height + (surfaceH == 0 ? S(2) : 0)));
          NavFill(g, path, navArea);
          g.Restore(st);
          // A hairline round the whole panel so it holds its edge on a light or dark desktop.
          using (var edge = new Pen(Color.FromArgb(t.Dark ? 70 : 40, t.Dark ? 255 : 16, t.Dark ? 255 : 43, t.Dark ? 255 : 70), Math.Max(1, scale)))
          using (var ep = Round(new RectangleF(bodyBox.X + 0.5f, bodyBox.Y + 0.5f, bw - 1, bh - 1), radius)) g.DrawPath(edge, ep);
        }
        int ox = bodyBox.X, oy = bodyBox.Y;
        DrawStateDot(g, ox + S(26), oy + head / 2f);
        using (var tf = Ltg.Font(Ltg.SizeTitle, true, scale))
        using (var sf = Ltg.Font(Ltg.SizeMeta, false, scale))
        using (var bf = Ltg.Font(Ltg.SizeLabel, true, scale))
        using (var navText = new SolidBrush(t.NavText))
        using (var navDim = new SolidBrush(t.NavTextSecondary)) {
          var one = new StringFormat { Trimming = StringTrimming.EllipsisCharacter, FormatFlags = StringFormatFlags.NoWrap };
          // ---- The buttons, right to left ----
          // The x that hides the button (from the menu, or the chip during a call, it comes back).
          closeBox = new Rectangle(bodyBox.Right - S(10) - S(28), oy + S(13), S(28), S(28));
          IconButton(g, closeBox, true);
          using (var pen = new Pen(t.NavTextSecondary, Math.Max(1.5f, 1.6f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round }) {
            float cx = closeBox.X + closeBox.Width / 2f, cy = closeBox.Y + closeBox.Height / 2f, d = F(4.5f);
            g.DrawLine(pen, cx - d, cy - d, cx + d, cy + d); g.DrawLine(pen, cx - d, cy + d, cx + d, cy - d);
          }
          // Start (the one orange signal) or Stop / Hang up (danger).
          actionBox = Rectangle.Empty;
          if (action.Length > 0 && ringing.Length == 0) {
            var stop = action == "Stop" || action == "Hang up";
            actionBox = TextButton(g, bf, action, closeBox.X - S(6), oy + S(12), stop ? "danger" : "signal");
          }
          // A meeting call ringing: Answer and Decline, words as well as colours.
          answerBox = declineBox = Rectangle.Empty;
          if (ringing.Length > 0) {
            answerBox = TextButton(g, bf, "Answer", closeBox.X - S(6), oy + S(12), "action");
            declineBox = TextButton(g, bf, "Decline", answerBox.X - S(6), oy + S(12), "danger");
          }
          int right = !declineBox.IsEmpty ? declineBox.X - S(6) : actionBox.IsEmpty ? closeBox.X - S(4) : actionBox.X - S(6);
          // The microphone button, during a call.
          micBox = Rectangle.Empty;
          if (micShown) { micBox = new Rectangle(right - S(28), oy + S(13), S(28), S(28)); DrawMicButton(g, micBox); right = micBox.X - S(4); }
          // The button for Smokey's window (the Ask chat, phone-sized), during a call: shows it, or tucks it away.
          windowBox = Rectangle.Empty;
          if (micShown) {
            windowBox = new Rectangle(right - S(28), oy + S(13), S(28), S(28));
            IconButton(g, windowBox, false);
            using (var pen = new Pen(t.NavText, Math.Max(1.4f, 1.5f * scale))) {
              float cx = windowBox.X + windowBox.Width / 2f, cy = windowBox.Y + windowBox.Height / 2f;
              using (var phone = Round(new RectangleF(cx - F(4.5f), cy - F(7), F(9), F(14)), F(2))) g.DrawPath(pen, phone);
              g.DrawLine(pen, cx - F(1.5f), cy + F(4.5f), cx + F(1.5f), cy + F(4.5f));
            }
            right = windowBox.X - S(4);
          }
          // The camera button: start a video call (a teammate picker, or a meeting on its own).
          videoBox = Rectangle.Empty;
          if (videoShown && ringing.Length == 0) {
            videoBox = new Rectangle(right - S(28), oy + S(13), S(28), S(28));
            IconButton(g, videoBox, false);
            using (var pen = new Pen(t.NavText, Math.Max(1.4f, 1.5f * scale)) { LineJoin = LineJoin.Round }) {
              float cx = videoBox.X + videoBox.Width / 2f, cy = videoBox.Y + videoBox.Height / 2f;
              using (var body = Round(new RectangleF(cx - F(7), cy - F(4.5f), F(9.5f), F(9)), F(2))) g.DrawPath(pen, body);
              g.DrawPolygon(pen, new[] { new PointF(cx + F(3.5f), cy - F(1.5f)), new PointF(cx + F(7), cy - F(4)), new PointF(cx + F(7), cy + F(4)), new PointF(cx + F(3.5f), cy + F(1.5f)) });
            }
            right = videoBox.X - S(4);
          }
          // The arrow that opens and closes the larger view.
          arrowBox = new Rectangle(right - S(28), oy + S(13), S(28), S(28));
          IconButton(g, arrowBox, false);
          using (var pen = new Pen(t.NavText, Math.Max(1.5f, 1.6f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round }) {
            float cx = arrowBox.X + arrowBox.Width / 2f, cy = arrowBox.Y + arrowBox.Height / 2f, d = F(4);
            if (Expanded) g.DrawLines(pen, new[] { new PointF(cx - d, cy + d / 2), new PointF(cx, cy - d / 2), new PointF(cx + d, cy + d / 2) });
            else g.DrawLines(pen, new[] { new PointF(cx - d, cy - d / 2), new PointF(cx, cy + d / 2), new PointF(cx + d, cy - d / 2) });
          }
          // ---- The name, the state and the version ----
          int tx = ox + S(46), room = arrowBox.X - S(8) - tx;
          g.DrawString(title, tf, navText, tx - S(1), oy + S(8));
          // The mic level, a thin rounded bar after the name, while listening.
          if (level >= 0) {
            float lx = tx + g.MeasureString(title, tf).Width + S(4), ly = oy + S(17), lw = F(36), lh = F(4);
            if (lx + lw < arrowBox.X - S(6)) {
              using (var track = Round(new RectangleF(lx, ly, lw, lh), lh / 2)) using (var tb = new SolidBrush(Color.FromArgb(46, 255, 255, 255))) g.FillPath(tb, track);
              float fw = Math.Max(lh, lw * Math.Min(100, level) / 100f);
              if (level > 0) using (var fp = Round(new RectangleF(lx, ly, fw, lh), lh / 2)) using (var fb = new SolidBrush(dot)) g.FillPath(fb, fp);
            }
          }
          var statusSize = g.MeasureString(status, sf);
          g.DrawString(status, sf, navDim, new RectangleF(tx, oy + S(29), room, S(19)), one);
          if (Version.Length > 0 && statusSize.Width + S(40) < room)
            using (var vb = new SolidBrush(Color.FromArgb(150, t.NavTextSecondary)))
              g.DrawString(Version, sf, vb, new RectangleF(tx + statusSize.Width + S(2), oy + S(29), room - statusSize.Width - S(2), S(19)), one);
          if (showInfo) {
            using (var rule = new Pen(t.NavDivider, Math.Max(1, scale))) g.DrawLine(rule, ox + S(14), oy + head - S(1), bodyBox.Right - S(14), oy + head - S(1));
            g.DrawString(info, sf, navDim, new RectangleF(ox + S(14), oy + head + S(1), bw - S(28), S(19)), one);
          }

          // ---- The larger view: the list on the working surface ----
          links.Clear(); rowLinks.Clear();
          float y = oy + head + infoH + (rows.Count > 0 ? S(10) : 0);
          if (rows.Count > 0)
            using (var hf = Ltg.Font(Ltg.SizeLabel, true, scale))
            using (var body = Ltg.Font(Ltg.SizeBody, false, scale))
            using (var meta = Ltg.Font(Ltg.SizeMeta, false, scale))
            using (var metaStrong = Ltg.Font(Ltg.SizeMeta, true, scale))
            using (var headB = new SolidBrush(t.Heading))
            using (var textB = new SolidBrush(t.Text))
            using (var dimB = new SolidBrush(t.TextSecondary)) {
              bool first = true;
              int lx = ox + pad, rx = bodyBox.Right - pad;
              foreach (var r in rows) {
                float cy = y + r.H - S(13);
                if (r.Kind == "head") {
                  if (!first) using (var rule = new Pen(t.Divider, Math.Max(1, scale))) g.DrawLine(rule, lx, y + S(5), rx, y + S(5));
                  if (r.Open.Length > 0) {
                    var hb = new Rectangle(lx - S(6), (int)y + S(8), rx - lx + S(12), r.H - S(9));
                    if (hover == hb) using (var p = Round(hb, F(Ltg.RadiusControl - 2))) using (var fb = new SolidBrush(t.Hover)) g.FillPath(fb, p);
                    rowLinks.Add(new KeyValuePair<Rectangle, string>(hb, r.Open));
                  }
                  g.DrawString(r.Text, hf, headB, new RectangleF(lx, cy - hf.GetHeight(g) / 2f, rx - lx, S(22)), one);
                  first = false;
                } else {
                  int textRight = rx, textLeft = lx + S(18);
                  if (r.Open.Length > 0) {
                    var rb = new Rectangle(lx - S(6), (int)y + S(1), rx - lx + S(12), r.H - S(2));
                    if (hover == rb) using (var p = Round(rb, F(Ltg.RadiusControl - 2))) using (var fb = new SolidBrush(t.Hover)) g.FillPath(fb, p);
                    rowLinks.Add(new KeyValuePair<Rectangle, string>(rb, r.Open));
                  }
                  if (r.Url.Length > 0) {
                    // Join: a secondary button (a word, a border and a fill, so it reads without colour).
                    var js = g.MeasureString("Join", metaStrong);
                    var jb = new Rectangle(rx - (int)js.Width - S(20), (int)(cy - S(11)), (int)js.Width + S(20), S(22));
                    bool on = hover == jb;
                    using (var p = Round(jb, F(Ltg.RadiusControl - 2))) {
                      using (var fb = new SolidBrush(on ? t.Hover : t.Subtle)) g.FillPath(fb, p);
                      using (var bp = new Pen(on ? t.ControlStrong : t.Divider, Math.Max(1, scale))) g.DrawPath(bp, p);
                    }
                    using (var lb = new SolidBrush(t.Link)) g.DrawString("Join", metaStrong, lb, jb.X + (jb.Width - js.Width) / 2f, jb.Y + (jb.Height - js.Height) / 2f);
                    links.Add(new KeyValuePair<Rectangle, string>(new Rectangle(jb.X - S(4), (int)y + S(1), jb.Width + S(8), r.H - S(2)), r.Url));
                    textRight = jb.X - S(8);
                  }
                  if (r.Late) textRight = Badge(g, meta, "Late", "late", textRight, cy) - S(8);
                  switch (r.Kind) {
                    case "more":
                      g.DrawString(r.Text, meta, dimB, new RectangleF(textLeft, cy - meta.GetHeight(g) / 2f, textRight - textLeft, S(20)), one);
                      break;
                    case "quiet":
                      if (r.Text.StartsWith("All clear")) { Glyph(g, "ok", lx + S(6), cy); g.DrawString(r.Text, body, textB, new RectangleF(textLeft, cy - body.GetHeight(g) / 2f, textRight - textLeft, S(22)), one); }
                      else g.DrawString(r.Text, body, dimB, new RectangleF(lx, cy - body.GetHeight(g) / 2f, textRight - lx, S(22)), one);
                      break;
                    case "meeting": {
                      // The time in a fixed column (Now as an info badge), then the title.
                      int col = textLeft - S(18);
                      if (r.Extra == "Now") { int bx = Badge(g, meta, "Now", "info", col + S(56), cy); }
                      else if (r.Extra.Length > 0) g.DrawString(r.Extra, meta, dimB, new RectangleF(col, cy - meta.GetHeight(g) / 2f, S(84), S(20)), one);
                      int titleX = col + S(92);
                      g.DrawString(r.Text, body, textB, new RectangleF(titleX, cy - body.GetHeight(g) / 2f, textRight - titleX, S(22)), one);
                      break;
                    }
                    default: {
                      int x = textLeft;
                      Glyph(g, r.Tone == "todo" && r.Late ? "todo-late" : r.Tone, lx + S(6), cy);
                      // A SmokeMonitor item: its severity as a tinted word first.
                      if (r.Extra.Length > 0) {
                        var es = g.MeasureString(r.Extra, metaStrong);
                        var eb = new Rectangle(x, (int)(cy - S(10)), (int)es.Width + S(12), S(20));
                        using (var p = Round(eb, F(Ltg.RadiusControl - 3))) using (var fb = new SolidBrush(ToneSurface(r.Tone))) g.FillPath(fb, p);
                        using (var tb = new SolidBrush(ToneColor(r.Tone))) g.DrawString(r.Extra, metaStrong, tb, eb.X + S(6), cy - es.Height / 2f);
                        x = eb.Right + S(8);
                      }
                      g.DrawString(r.Text, body, textB, new RectangleF(x, cy - body.GetHeight(g) / 2f, textRight - x, S(22)), one);
                      break;
                    }
                  }
                }
                y += r.H;
              }
            }

          // ---- The notice: a Banner (tone surface, a glyph and words), never colour alone ----
          noticeBox = Rectangle.Empty;
          if (notice.Length > 0) {
            int top = oy + head + infoH + listH + (rows.Count > 0 ? 0 : S(10));
            var box = new Rectangle(ox + S(10), top, bw - S(20), noticeH - S(10) - (rows.Count > 0 ? 0 : S(0)));
            if (rows.Count > 0) box.Y -= S(2);
            string tone;
            switch (noticeKind) {
              case "update": tone = "info"; break;
              case "updating": tone = "warn"; break;
              case "updated": tone = "ok"; break;
              case "failed": case "alert": tone = "bad"; break;
              case "meeting": tone = "info"; break;
              default: tone = "neutral"; break;
            }
            bool clickable = noticeKind == "update" || noticeKind == "failed" || noticeKind == "meeting";
            bool on = clickable && hover == box;
            using (var p = Round(box, F(Ltg.RadiusControl))) {
              using (var b = new SolidBrush(ToneSurface(tone))) g.FillPath(b, p);
              if (on) using (var hb = new SolidBrush(Color.FromArgb(t.Dark ? 18 : 10, t.Dark ? 255 : 0, t.Dark ? 255 : 0, t.Dark ? 255 : 0))) g.FillPath(hb, p);
              using (var bp = new Pen(Color.FromArgb(t.Dark ? 90 : 60, ToneColor(tone)), Math.Max(1, scale))) g.DrawPath(bp, p);
            }
            using (var nf = Ltg.Font(Ltg.SizeLabel, false, scale))
            using (var nfs = Ltg.Font(Ltg.SizeLabel, true, scale)) {
              float lineH = nf.GetHeight(g);
              BannerGlyph(g, tone, box.X + S(18), box.Y + S(9) + lineH / 2f);
              var textBox = new RectangleF(box.X + S(32), box.Y + S(9), box.Width - S(32) - (clickable ? S(26) : S(12)), box.Height - S(14));
              // The words before the first ": " (SmokeMonitor, Update available) in the tone's colour, as the banner's title.
              int colon = notice.IndexOf(": ");
              string lead = colon > 0 && colon <= 24 ? notice.Substring(0, colon + 1) : "", rest = lead.Length > 0 ? notice.Substring(colon + 2) : notice;
              var wrap = new StringFormat { Trimming = StringTrimming.EllipsisWord };
              using (var tb = new SolidBrush(ToneColor(tone)))
              using (var xb = new SolidBrush(t.Text)) {
                if (lead.Length > 0) {
                  // The title on the first line, then the rest after it (wrapping under it).
                  var ls = g.MeasureString(lead + " ", nfs, new PointF(0, 0), StringFormat.GenericTypographic);
                  g.DrawString(lead, nfs, tb, textBox.X, textBox.Y);
                  float indent = ls.Width + F(4);
                  // The first line's remainder beside the title; any further lines under it.
                  string firstPart = FitWords(g, rest, nf, textBox.Width - indent);
                  g.DrawString(firstPart, nf, xb, new RectangleF(textBox.X + indent, textBox.Y, textBox.Width - indent, lineH + 2), new StringFormat { FormatFlags = StringFormatFlags.NoWrap, Trimming = StringTrimming.EllipsisCharacter });
                  string more = rest.Substring(Math.Min(rest.Length, firstPart.Length)).Trim();
                  if (more.Length > 0) g.DrawString(more, nf, xb, new RectangleF(textBox.X, textBox.Y + lineH, textBox.Width, textBox.Height - lineH + 2), wrap);
                } else g.DrawString(notice, nf, xb, new RectangleF(textBox.X, textBox.Y, textBox.Width, textBox.Height + 2), wrap);
              }
              if (clickable)
                using (var pen = new Pen(ToneColor(tone), Math.Max(1.5f, 1.6f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round }) {
                  float cx = box.Right - S(14), cy = box.Y + box.Height / 2f, d = F(3.5f);
                  g.DrawLines(pen, new[] { new PointF(cx - d / 2, cy - d), new PointF(cx + d / 2, cy), new PointF(cx - d / 2, cy + d) });
                }
            }
            if (clickable) noticeBox = box;
          }
        }
        Apply(bmp);
      }
    }

    // How many lines the banner's words take at this width, laid out as the banner draws them.
    int NoticeLines(Graphics g, Font nf, Font nfs, float width) {
      int colon = notice.IndexOf(": ");
      string lead = colon > 0 && colon <= 24 ? notice.Substring(0, colon + 1) : "", rest = lead.Length > 0 ? notice.Substring(colon + 2) : notice;
      float lineH = nf.GetHeight(g);
      if (lead.Length == 0) return Math.Max(1, (int)Math.Ceiling(g.MeasureString(notice, nf, (int)width).Height / lineH - 0.25f));
      float indent = g.MeasureString(lead + " ", nfs, new PointF(0, 0), StringFormat.GenericTypographic).Width + F(4);
      string first = FitWords(g, rest, nf, width - indent);
      string more = rest.Substring(Math.Min(rest.Length, first.Length)).Trim();
      return 1 + (more.Length == 0 ? 0 : Math.Max(1, (int)Math.Ceiling(g.MeasureString(more, nf, (int)width).Height / lineH - 0.25f)));
    }

    // The words of `text` that fit on one line `width` wide (whole words; at least one).
    static string FitWords(Graphics g, string text, Font f, float width) {
      var words = text.Split(' ');
      string fit = "";
      for (int i = 0; i < words.Length; i++) {
        string next = fit.Length == 0 ? words[i] : fit + " " + words[i];
        if (g.MeasureString(next, f).Width > width && fit.Length > 0) break;
        fit = next;
      }
      return fit;
    }

    // The banner's glyph (ToneGlyph): a circle with a tick, a triangle with "!", a circle with "!", a circle with "i".
    void BannerGlyph(Graphics g, string tone, float cx, float cy) {
      float r = F(8);
      Color c = ToneColor(tone), on = ToneSurface(tone);
      using (var b = new SolidBrush(c))
      using (var mark = new Pen(on, Math.Max(1.6f, 1.8f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round }) {
        if (tone == "warn") {
          using (var tri = new GraphicsPath()) {
            tri.AddPolygon(new[] { new PointF(cx, cy - r), new PointF(cx + r * 1.05f, cy + r * 0.85f), new PointF(cx - r * 1.05f, cy + r * 0.85f) });
            g.FillPath(b, tri);
          }
          g.DrawLine(mark, cx, cy - r * 0.35f, cx, cy + r * 0.2f); g.DrawLine(mark, cx, cy + r * 0.52f, cx, cy + r * 0.55f);
          return;
        }
        g.FillEllipse(b, cx - r, cy - r, 2 * r, 2 * r);
        switch (tone) {
          case "ok": g.DrawLines(mark, new[] { new PointF(cx - r * 0.45f, cy), new PointF(cx - r * 0.1f, cy + r * 0.35f), new PointF(cx + r * 0.45f, cy - r * 0.35f) }); break;
          case "bad": g.DrawLine(mark, cx, cy - r * 0.5f, cx, cy + r * 0.1f); g.DrawLine(mark, cx, cy + r * 0.45f, cx, cy + r * 0.48f); break;
          case "info": g.DrawLine(mark, cx, cy - r * 0.1f, cx, cy + r * 0.5f); g.DrawLine(mark, cx, cy - r * 0.48f, cx, cy - r * 0.45f); break;
          default: using (var d = new SolidBrush(on)) g.FillEllipse(d, cx - r * 0.25f, cy - r * 0.25f, r * 0.5f, r * 0.5f); break;
        }
      }
    }

    static GraphicsPath Round(RectangleF r, float radius) {
      var p = new GraphicsPath(); float d = Math.Min(radius * 2, Math.Min(r.Width, r.Height));
      p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
      p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90); p.CloseFigure();
      return p;
    }
    static GraphicsPath Round(Rectangle r, float radius) { return Round(new RectangleF(r.X, r.Y, r.Width, r.Height), radius); }

    /// <summary>The last picture drawn (for the self-test and -Preview).</summary>
    public Bitmap Last;
    void Apply(Bitmap bmp) {
      if (Last != null) Last.Dispose();
      Last = (Bitmap)bmp.Clone();
      IntPtr screen = GetDC(IntPtr.Zero), mem = CreateCompatibleDC(screen), hbmp = bmp.GetHbitmap(Color.FromArgb(0)), old = SelectObject(mem, hbmp);
      try {
        var size = new Size(bmp.Width, bmp.Height); var src = new Point(0, 0);
        if (IsHandleCreated && Height > 0 && size.Height != Height) {
          var area = Screen.FromPoint(new Point(Left + Width / 2, Top + Height / 2)).WorkingArea;
          if (Top + Height / 2 > area.Top + area.Height / 2) Top -= size.Height - Height;
          if (Left + size.Width > area.Right) Left = area.Right - size.Width - S(8);
        }
        var dst = new Point(Left, Top);
        var blend = new Blend { Op = 0, Flags = 0, Alpha = 255, Format = 1 };
        Size = size;
        UpdateLayeredWindow(Handle, screen, ref dst, ref size, mem, ref src, 0, ref blend, 2);
      } finally { SelectObject(mem, old); DeleteObject(hbmp); DeleteDC(mem); ReleaseDC(IntPtr.Zero, screen); }
    }

    protected override void OnMouseDown(MouseEventArgs e) {
      if (!bodyBox.Contains(e.Location)) return;  // the shadow
      if (e.Button == MouseButtons.Right) { Clicks.Enqueue("menu"); return; }
      if (e.Button != MouseButtons.Left) return;
      down = true; dragging = false; downAt = e.Location;
    }
    // Hover names each button (the tooltip), since the button is a picture.
    string TipAt(Point p) {
      if (answerBox.Contains(p)) return "Answer the call: the meeting opens";
      if (declineBox.Contains(p)) return "Decline the call";
      if (micBox.Contains(p)) return muted ? "Unmute the microphone" : "Mute the microphone (Smokey stops hearing you; the call goes on)";
      if (mini) return "Show the floating button";
      if (windowBox.Contains(p)) return "Show or tuck away Smokey's window (the Ask chat)";
      if (closeBox.Contains(p)) return "Hide the floating button (bring it back from the tray icon)";
      if (videoBox.Contains(p)) return "Start a video call: pick teammates, or a new meeting";
      if (arrowBox.Contains(p)) return Expanded ? "Smaller view" : "Larger view";
      if (Expanded && LinkAt(p) == null && RowLinkAt(p) != null) return RowLinkAt(p).IndexOf("outlook.", StringComparison.OrdinalIgnoreCase) >= 0 ? "Open this meeting in Outlook" : RowLinkAt(p).IndexOf("/smokemonitor/", StringComparison.OrdinalIgnoreCase) >= 0 ? "Open in SmokeMonitor" : "Open in Project Check-in";
      if (actionBox.Contains(p)) return action == "Stop" ? "End the conversation" : action == "Hang up" ? "Hang up: leave the meeting (its window closes)" : "Talk to Smokey";
      return "";
    }
    // The button under the pointer, drawn a shade lighter.
    Rectangle HoverAt(Point p) {
      foreach (var b in new[] { answerBox, declineBox, micBox, windowBox, closeBox, videoBox, arrowBox, actionBox, noticeBox }) if (!b.IsEmpty && b.Contains(p)) return b;
      foreach (var l in links) if (l.Key.Contains(p)) {
        // The Join button itself (the drawn one sits inside the wider hit box).
        return new Rectangle(l.Key.X + S(4), l.Key.Y + (l.Key.Height - S(22)) / 2, l.Key.Width - S(8), S(22));
      }
      if (Expanded) foreach (var l in rowLinks) if (l.Key.Contains(p)) return l.Key;
      return Rectangle.Empty;
    }
    protected override void OnMouseMove(MouseEventArgs e) {
      if (!down) {
        var t2 = TipAt(e.Location); if (t2 != tipText) { tipText = t2; tip.SetToolTip(this, t2); }
        var hv = HoverAt(e.Location); if (hv != hover) { hover = hv; Cursor = hv.IsEmpty ? Cursors.Default : Cursors.Hand; Render(); }
        return;
      }
      if (!dragging && Math.Abs(e.X - downAt.X) + Math.Abs(e.Y - downAt.Y) > S(4)) dragging = true;
      if (dragging) { Left += e.X - downAt.X; Top += e.Y - downAt.Y; }
    }
    protected override void OnMouseLeave(EventArgs e) {
      base.OnMouseLeave(e);
      if (!hover.IsEmpty) { hover = Rectangle.Empty; Cursor = Cursors.Default; Render(); }
    }
    protected override void OnMouseUp(MouseEventArgs e) {
      if (e.Button != MouseButtons.Left || !down) return;
      down = false;
      if (dragging) { Clicks.Enqueue("moved|" + Left + "," + Top); return; }
      if (answerBox.Contains(e.Location)) Clicks.Enqueue("answer");
      else if (declineBox.Contains(e.Location)) Clicks.Enqueue("decline");
      else if (micBox.Contains(e.Location)) Clicks.Enqueue("mute");
      else if (mini && ringing.Length == 0) Clicks.Enqueue("restore");
      else if (closeBox.Contains(e.Location)) Clicks.Enqueue("hide");
      else if (windowBox.Contains(e.Location)) Clicks.Enqueue("front");
      else if (videoBox.Contains(e.Location)) Clicks.Enqueue("video");
      else if (actionBox.Contains(e.Location)) Clicks.Enqueue(action == "Stop" ? "stop" : action == "Hang up" ? "hangup" : "start");
      else if (noticeBox.Contains(e.Location)) Clicks.Enqueue("notice");
      else if (Expanded && LinkAt(e.Location) != null) Clicks.Enqueue("open|" + LinkAt(e.Location));
      else if (Expanded && RowLinkAt(e.Location) != null) Clicks.Enqueue("item|" + RowLinkAt(e.Location));
      else if (arrowBox.Contains(e.Location)) { Expanded = !Expanded; Clicks.Enqueue("expanded|" + (Expanded ? "1" : "0")); Render(); }
      else Clicks.Enqueue("front");
    }
    string LinkAt(Point p) {
      foreach (var l in links) if (l.Key.Contains(p)) return l.Value;
      return null;
    }
    string RowLinkAt(Point p) {
      foreach (var l in rowLinks) if (l.Key.Contains(p)) return l.Value;
      return null;
    }
    protected override void OnMouseDoubleClick(MouseEventArgs e) {
      if (e.Button == MouseButtons.Left && !mini && bodyBox.Contains(e.Location) && !(Expanded && RowLinkAt(e.Location) != null) && !actionBox.Contains(e.Location) && !arrowBox.Contains(e.Location) && !noticeBox.Contains(e.Location) && !micBox.Contains(e.Location) && !closeBox.Contains(e.Location) && !windowBox.Contains(e.Location) && !answerBox.Contains(e.Location) && !declineBox.Contains(e.Location) && !videoBox.Contains(e.Location)) Clicks.Enqueue("activity");
    }
  }

  /// <summary>
  /// The Video call picker: tick the teammates and rooms to ring and choose Call, or New meeting for one on its own.
  /// Answers "call|id,id", "new" or "cancel". Drawn with the Limestone design system (class Ltg): the navigation
  /// gradient header with the title and a close x, people and rooms as 48px rows (an initials circle for a person,
  /// a screen for a room, with "Room" written under it) that show a ticked box and a tinted fill when chosen, a
  /// primary Call, a secondary New meeting and a quiet Cancel. Every word is measured: nothing is cut off; the
  /// dialog grows to fit long names (up to a limit) and the list scrolls past seven rows.
  /// Keyboard: Up and Down move between rows, Space ticks, Tab moves to the buttons, Enter calls, Esc cancels.
  /// </summary>
  public static class CallPicker {
    public static string Pick(string[] names, string[] ids, int x, int y) {
      using (var f = new PickerForm(names, ids, Ltg.Current(), 0f)) {
        var area = Screen.FromPoint(new Point(x, y)).WorkingArea;
        f.Left = Math.Max(area.Left, Math.Min(x, area.Right - f.Width)); f.Top = Math.Max(area.Top, Math.Min(y, area.Bottom - f.Height));
        f.ShowDialog();
        return f.Answer;
      }
    }
    /// <summary>A picture of the picker (for -Test and -Preview): these names, at this display scale (1, 1.25, 1.5),
    /// "light" or "dark", with these rows ticked.</summary>
    public static Bitmap Sample(string[] names, string[] ids, float scale, string theme, int[] ticked) {
      using (var f = new PickerForm(names, ids, theme == "dark" ? Ltg.DuskNeutral : Ltg.Light, scale)) {
        foreach (var i in ticked ?? new int[0]) f.Toggle(i);
        var bmp = new Bitmap(f.ClientSize.Width, f.ClientSize.Height, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(bmp)) f.Draw(g);
        return bmp;
      }
    }
    /// <summary>Whether every word fits at this scale (the self-test): "" or what doesn't.</summary>
    public static string Overflow(string[] names, string[] ids, float scale) {
      using (var f = new PickerForm(names, ids, Ltg.Light, scale)) return f.Overflow;
    }
  }

  class PickerForm : Form {
    readonly string[] names, ids, subs;
    readonly bool[] rooms, picked;
    // Each row's kind from its id: 'h' a group heading ("Meeting rooms", "People"), 's' a meeting room (its space's
    // call: one at a time, never rung), 'd' someone's PC, 'p' a person. And each row's top and height in the list.
    readonly char[] kinds;
    int[] rowTop, rowHt; int total;
    readonly Ltg t;
    readonly float scale;
    public string Answer = "cancel";
    public string Overflow = "";
    const string Title = "Video call", Prompt = "Who should Smokey ring, or which room to meet in?";
    string hint;
    // Layout, in pixels at this scale.
    int w, head, promptH, listTop, rowH, headRowH, listH, hintTop, hintH, buttonsTop, h, scroll;
    Rectangle closeBox, callBox, meetingBox, cancelBox;
    int hoverRow = -1; Rectangle hoverBox = Rectangle.Empty;
    // Keyboard focus: a row index, or -2 Call, -3 New meeting, -4 Cancel. Its ring shows once the keyboard is used.
    int focus = 0; bool keyboard;
    Point dragFrom; bool dragging;

    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);

    public PickerForm(string[] names, string[] ids, Ltg theme, float forcedScale) {
      t = theme;
      int n = Math.Min(names.Length, ids.Length);
      this.names = new string[n]; this.ids = new string[n]; subs = new string[n]; rooms = new bool[n]; picked = new bool[n]; kinds = new char[n];
      bool anyRoom = false;
      for (int i = 0; i < n; i++) {
        string name = names[i] ?? "";
        this.ids[i] = ids[i] ?? "";
        kinds[i] = this.ids[i].StartsWith("h:") ? 'h' : this.ids[i].StartsWith("s:") ? 's' : this.ids[i].StartsWith("d:") || name.StartsWith("Room: ") ? 'd' : 'p';
        rooms[i] = kinds[i] == 's' || kinds[i] == 'd';
        if (kinds[i] == 's') anyRoom = true;
        string sub = kinds[i] == 's' ? "Meeting room" : kinds[i] == 'd' ? "PC" : "";
        int tab = name.IndexOf('\t');
        if (tab >= 0) { sub = name.Substring(tab + 1); name = name.Substring(0, tab); }
        else if (name.StartsWith("Room: ")) {
          // An older Project Check-in: "Room: GROZA (Zack's)", the PC's name and whose it is under it.
          name = name.Substring(6);
          int open = name.LastIndexOf(" (");
          if (open > 0 && name.EndsWith(")")) { sub = name.Substring(open + 2, name.Length - open - 3) + " PC"; name = name.Substring(0, open); }
        }
        this.names[i] = name; subs[i] = kinds[i] == 'h' ? "" : sub;
      }
      focus = Array.FindIndex(kinds, k => k != 'h'); if (focus < 0) focus = -3;
      int people = 0; foreach (var k in kinds) if (k != 'h') people++;
      hint = people == 0 ? "No teammates or rooms to ring: start a new meeting instead."
        : anyRoom ? "Pick a room to meet in its call: its screen joins by itself, and anyone you tick is rung into it. New meeting rings nobody."
        : "New meeting rings nobody; ring people from inside it.";
      FormBorderStyle = FormBorderStyle.None; StartPosition = FormStartPosition.Manual; TopMost = true; ShowInTaskbar = true;
      Text = Title; KeyPreview = true; DoubleBuffered = true; AccessibleName = Title + ": " + Prompt;
      if (forcedScale > 0) scale = forcedScale; else using (var g = CreateGraphics()) scale = g.DpiX / 96f;
      Measure();
      ClientSize = new Size(w, h);
    }
    protected override CreateParams CreateParams {
      get { var cp = base.CreateParams; cp.ClassStyle |= 0x00020000; /* drop shadow */ return cp; }
    }
    protected override void OnHandleCreated(EventArgs e) {
      base.OnHandleCreated(e);
      // Windows 11: the system's rounded corners (and its shadow) on a borderless window.
      try { int round = 2; DwmSetWindowAttribute(Handle, 33 /* DWMWA_WINDOW_CORNER_PREFERENCE */, ref round, 4); } catch { }
    }
    protected override void OnShown(EventArgs e) { base.OnShown(e); Activate(); }

    int S(float v) { return (int)Math.Round(v * scale); }
    float F(float v) { return v * scale; }
    public void Toggle(int i) {
      if (i < 0 || i >= picked.Length || kinds[i] == 'h') return;
      picked[i] = !picked[i];
      // One meeting room at a time: you meet in one room's call.
      if (picked[i] && kinds[i] == 's') for (int j = 0; j < picked.Length; j++) if (j != i && kinds[j] == 's') picked[j] = false;
      Invalidate();
    }
    int Count() { int c = 0; foreach (var p in picked) if (p) c++; return c; }
    bool RoomPicked() { for (int i = 0; i < picked.Length; i++) if (picked[i] && kinds[i] == 's') return true; return false; }
    string CallWords() { if (RoomPicked()) return "Join room"; int c = Count(); return c > 1 ? "Call " + c : "Call"; }

    void Measure() {
      using (var tmp = new Bitmap(1, 1)) using (var g = Graphics.FromImage(tmp))
      using (var titleF = Ltg.Font(Ltg.SizeH3, true, scale)) using (var label = Ltg.Font(Ltg.SizeLabel, true, scale))
      using (var body = Ltg.Font(Ltg.SizeBody, false, scale)) using (var bodyStrong = Ltg.Font(Ltg.SizeBody, true, scale))
      using (var meta = Ltg.Font(Ltg.SizeMeta, false, scale)) {
        g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        int pad = S(20);
        // Wide enough for the longest name (up to a limit) and the three buttons side by side.
        float widest = 0;
        for (int i = 0; i < names.Length; i++) widest = Math.Max(widest, Math.Max(g.MeasureString(names[i], bodyStrong).Width, g.MeasureString(subs[i], meta).Width));
        float callW = Math.Max(g.MeasureString("Call 99", label).Width, g.MeasureString("Join room", label).Width);
        float buttons = g.MeasureString("Cancel", label).Width + g.MeasureString("New meeting", label).Width + callW + 3 * S(32) + 2 * S(8);
        int need = (int)Math.Ceiling(Math.Max(widest + S(36) + S(16) + S(14) + S(20) + S(16), buttons)) + 2 * pad;
        w = Math.Max(S(380), Math.Min(S(560), need));
        head = S(56);
        int textW = w - 2 * pad;
        promptH = (int)Math.Ceiling(g.MeasureString(Prompt, label, textW).Height);
        listTop = head + S(16) + promptH + S(10);
        rowH = S(48); headRowH = S(30);
        rowTop = new int[names.Length]; rowHt = new int[names.Length]; total = 0;
        for (int i = 0; i < names.Length; i++) { rowTop[i] = total; rowHt[i] = kinds[i] == 'h' ? headRowH : rowH; total += rowHt[i]; }
        // At most about seven rows show; the list scrolls past that.
        listH = names.Length == 0 ? S(8) : Math.Min(total, 7 * rowH) + S(4);
        hintTop = listTop + listH + S(12);
        hintH = (int)Math.Ceiling(g.MeasureString(hint, meta, textW).Height);
        buttonsTop = hintTop + hintH + S(16);
        h = buttonsTop + S(36) + S(20);
        // What doesn't fit (the self-test): a name past the widest the dialog goes, or a word wider than its line.
        for (int i = 0; i < names.Length; i++) if (g.MeasureString(names[i], bodyStrong).Width > w - 2 * pad - S(36) - S(16) - S(14) - S(20) - S(16) + S(2)) Overflow += names[i] + " is cut short. ";
        if (buttons > w - 2 * pad + S(1)) Overflow += "The buttons don't fit. ";
        closeBox = new Rectangle(w - S(12) - S(32), (head - S(32)) / 2, S(32), S(32));
        var call = new SizeF(callW, 0); var meet = g.MeasureString("New meeting", label); var cancel = g.MeasureString("Cancel", label);
        callBox = new Rectangle(w - pad - (int)call.Width - S(32), buttonsTop, (int)call.Width + S(32), S(36));
        meetingBox = new Rectangle(callBox.X - S(8) - (int)meet.Width - S(32), buttonsTop, (int)meet.Width + S(32), S(36));
        cancelBox = new Rectangle(pad - S(10), buttonsTop, (int)cancel.Width + S(20), S(36));
      }
    }

    Rectangle RowBox(int i) { return new Rectangle(S(12), listTop + S(2) + rowTop[i] - scroll, w - S(24), rowHt[i] - S(2)); }
    int View() { return listH - S(4); }
    int RowAt(Point p) {
      if (p.Y < listTop || p.Y >= listTop + listH) return -1;
      for (int i = 0; i < names.Length; i++) if (kinds[i] != 'h' && RowBox(i).Contains(p)) return i;
      return -1;
    }
    void ScrollTo(int i) {
      int max = Math.Max(0, total - View());
      // A row just under a heading brings the heading into view too.
      int top = i > 0 && kinds[i - 1] == 'h' ? rowTop[i - 1] : rowTop[i];
      if (top < scroll) scroll = top;
      if (rowTop[i] + rowHt[i] > scroll + View()) scroll = rowTop[i] + rowHt[i] - View();
      scroll = Math.Max(0, Math.Min(max, scroll));
    }

    static GraphicsPath Round(RectangleF r, float radius) {
      var p = new GraphicsPath(); float d = Math.Min(radius * 2, Math.Min(r.Width, r.Height));
      p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
      p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90); p.CloseFigure();
      return p;
    }
    static GraphicsPath Round(Rectangle r, float radius) { return Round(new RectangleF(r.X, r.Y, r.Width, r.Height), radius); }

    protected override void OnPaint(PaintEventArgs e) { Draw(e.Graphics); }

    public void Draw(Graphics g) {
      g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
      g.Clear(t.Surface);
      int pad = S(20);
      using (var titleF = Ltg.Font(Ltg.SizeH3, true, scale)) using (var label = Ltg.Font(Ltg.SizeLabel, true, scale))
      using (var body = Ltg.Font(Ltg.SizeBody, false, scale)) using (var bodyStrong = Ltg.Font(Ltg.SizeBody, true, scale))
      using (var meta = Ltg.Font(Ltg.SizeMeta, false, scale)) using (var metaStrong = Ltg.Font(Ltg.SizeMeta, true, scale))
      using (var textB = new SolidBrush(t.Text)) using (var dimB = new SolidBrush(t.TextSecondary)) using (var headB = new SolidBrush(t.Heading)) {
        // ---- The header: the navigation gradient, the title and the x ----
        var hr = new Rectangle(0, 0, w, head);
        using (var fill = new LinearGradientBrush(new Rectangle(0, -1, w, head + 2), t.NavTop, t.NavBottom, 90f)) g.FillRectangle(fill, hr);
        using (var gp = new GraphicsPath()) {
          var gr = new RectangleF(-F(60), -F(70), F(220), F(150)); gp.AddEllipse(gr);
          using (var glow = new PathGradientBrush(gp) { CenterColor = Ltg.NavGlow, SurroundColors = new[] { Color.FromArgb(0, Ltg.NavGlow) } }) g.FillEllipse(glow, gr);
        }
        // A camera before the title, in the navigation's soft blue.
        using (var pen = new Pen(t.NavIcon, Math.Max(1.5f, 1.7f * scale)) { LineJoin = LineJoin.Round }) {
          float cx = pad + F(10), cy = head / 2f;
          using (var cam = Round(new RectangleF(cx - F(10), cy - F(6.5f), F(13.5f), F(13)), F(3))) g.DrawPath(pen, cam);
          g.DrawPolygon(pen, new[] { new PointF(cx + F(5), cy - F(2)), new PointF(cx + F(10), cy - F(5.5f)), new PointF(cx + F(10), cy + F(5.5f)), new PointF(cx + F(5), cy + F(2)) });
        }
        using (var nt = new SolidBrush(t.NavText)) g.DrawString(Title, titleF, nt, pad + F(28), (head - titleF.GetHeight(g)) / 2f);
        if (hoverBox == closeBox) using (var p = Round(closeBox, F(Ltg.RadiusControl))) using (var hb = new SolidBrush(Color.FromArgb(46, 255, 255, 255))) g.FillPath(hb, p);
        using (var pen = new Pen(t.NavTextSecondary, Math.Max(1.6f, 1.7f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round }) {
          float cx = closeBox.X + closeBox.Width / 2f, cy = closeBox.Y + closeBox.Height / 2f, d = F(5);
          g.DrawLine(pen, cx - d, cy - d, cx + d, cy + d); g.DrawLine(pen, cx - d, cy + d, cx + d, cy - d);
        }

        // ---- The question ----
        g.DrawString(Prompt, label, headB, new RectangleF(pad, head + S(16), w - 2 * pad, promptH + S(2)));

        // ---- The rows ----
        var state = g.Save();
        g.SetClip(new Rectangle(0, listTop, w, listH));
        for (int i = 0; i < names.Length; i++) {
          var box = RowBox(i);
          if (box.Bottom < listTop || box.Top > listTop + listH) continue;
          if (kinds[i] == 'h') {
            // A group heading: the words in the label style, a hairline after them.
            var hs = g.MeasureString(names[i], metaStrong);
            float hy = box.Bottom - hs.Height - F(2);
            g.DrawString(names[i], metaStrong, dimB, box.X + S(6), hy);
            using (var rule = new Pen(t.Divider, Math.Max(1f, scale))) g.DrawLine(rule, box.X + S(6) + hs.Width + S(6), hy + hs.Height / 2f, box.Right - S(6), hy + hs.Height / 2f);
            continue;
          }
          bool on = picked[i], over = hoverRow == i;
          if (on || over)
            using (var p = Round(box, F(Ltg.RadiusControl)))
            using (var fb = new SolidBrush(on ? t.Selected : t.Subtle)) g.FillPath(fb, p);
          if (on) using (var p = Round(box, F(Ltg.RadiusControl))) using (var bp = new Pen(t.ControlStrong, Math.Max(1f, scale))) g.DrawPath(bp, p);
          if (keyboard && focus == i) using (var p = Round(new RectangleF(box.X + F(1.5f), box.Y + F(1.5f), box.Width - F(3), box.Height - F(3)), F(Ltg.RadiusControl - 1))) using (var fp = new Pen(t.Focus, Math.Max(2f, 2f * scale))) g.DrawPath(fp, p);
          float cy = box.Y + box.Height / 2f;
          // The tick box (the selected state's shape: never colour alone).
          var cb = new RectangleF(box.X + S(14), cy - F(10), F(20), F(20));
          using (var p = Round(cb, F(4))) {
            if (on) using (var fb = new SolidBrush(t.Check)) g.FillPath(fb, p);
            else using (var bp = new Pen(t.ControlBorder, Math.Max(1.5f, 1.5f * scale))) g.DrawPath(bp, p);
          }
          if (on) using (var tick = new Pen(t.OnCheck, Math.Max(1.8f, 2f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round })
            g.DrawLines(tick, new[] { new PointF(cb.X + F(5), cb.Y + F(10.5f)), new PointF(cb.X + F(8.5f), cb.Y + F(14)), new PointF(cb.X + F(15), cb.Y + F(6.5f)) });
          // A person: their initials in a circle. A room: a screen on a stand.
          float ax = cb.Right + S(14) + F(16), ar = F(16);
          if (rooms[i]) {
            bool meetingRoom = kinds[i] == 's';
            using (var p = Round(new RectangleF(ax - ar, cy - ar, 2 * ar, 2 * ar), F(Ltg.RadiusControl))) using (var fb = new SolidBrush(meetingRoom ? t.InfoSurface : t.NeutralSurface)) g.FillPath(fb, p);
            using (var pen = new Pen(meetingRoom ? t.Info : t.TextSecondary, Math.Max(1.5f, 1.6f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round, LineJoin = LineJoin.Round }) {
              using (var scr = Round(new RectangleF(ax - F(8), cy - F(7), F(16), F(10.5f)), F(2))) g.DrawPath(pen, scr);
              g.DrawLine(pen, ax, cy + F(3.5f), ax, cy + F(6.5f)); g.DrawLine(pen, ax - F(4), cy + F(7), ax + F(4), cy + F(7));
            }
          } else {
            using (var fb = new SolidBrush(t.NeutralSurface)) g.FillEllipse(fb, ax - ar, cy - ar, 2 * ar, 2 * ar);
            using (var eb = new Pen(t.Divider, Math.Max(1f, scale))) g.DrawEllipse(eb, ax - ar, cy - ar, 2 * ar, 2 * ar);
            string ini = Initials(names[i]);
            var isz = g.MeasureString(ini, metaStrong);
            using (var ib = new SolidBrush(t.Heading)) g.DrawString(ini, metaStrong, ib, ax - isz.Width / 2f, cy - isz.Height / 2f);
          }
          float tx = ax + ar + S(12), tw = box.Right - tx - S(12);
          var one = new StringFormat { Trimming = StringTrimming.EllipsisCharacter, FormatFlags = StringFormatFlags.NoWrap };
          if (subs[i].Length > 0) {
            float nh = bodyStrong.GetHeight(g), sh = meta.GetHeight(g), top = cy - (nh + sh) / 2f;
            g.DrawString(names[i], bodyStrong, headB, new RectangleF(tx, top, tw, nh + 2), one);
            g.DrawString(subs[i], meta, dimB, new RectangleF(tx, top + nh, tw, sh + 2), one);
          } else g.DrawString(names[i], bodyStrong, headB, new RectangleF(tx, cy - bodyStrong.GetHeight(g) / 2f, tw, bodyStrong.GetHeight(g) + 2), one);
        }
        g.Restore(state);
        // More rows than fit: a thin bar shows where the list is, and a hairline marks the edges.
        if (total > View()) {
          float track = listH - S(8);
          float bh = Math.Max(F(24), track * View() / (float)total), by = listTop + S(4) + (track - bh) * scroll / Math.Max(1, total - View());
          using (var p = Round(new RectangleF(w - S(8), by, F(4), bh), F(2))) using (var sb = new SolidBrush(t.ControlBorder)) g.FillPath(sb, p);
          using (var rule = new Pen(t.Divider, Math.Max(1f, scale))) { g.DrawLine(rule, pad, listTop, w - pad, listTop); g.DrawLine(rule, pad, listTop + listH, w - pad, listTop + listH); }
        }

        // ---- The hint, in full ----
        g.DrawString(hint, meta, dimB, new RectangleF(pad, hintTop, w - 2 * pad, hintH + S(2)));

        // ---- The buttons: Cancel (quiet), New meeting (secondary), Call (primary) ----
        int c = Count();
        var callNow = new Rectangle(callBox.Right - ((int)g.MeasureString(CallWords(), label).Width + S(32)), callBox.Y, (int)g.MeasureString(CallWords(), label).Width + S(32), callBox.Height);
        callBox = callNow;
        bool enabled = c > 0;
        using (var p = Round(callBox, F(Ltg.RadiusControl))) {
          using (var fb = new SolidBrush(!enabled ? t.Disabled : hoverBox == callBox ? t.PrimaryHover : t.Primary)) g.FillPath(fb, p);
          if (!enabled) using (var bp = new Pen(t.DisabledBorder, Math.Max(1f, scale))) g.DrawPath(bp, p);
          else using (var sheen = new LinearGradientBrush(new Rectangle(callBox.X, callBox.Y - 1, callBox.Width, callBox.Height + 2), Color.FromArgb(31, 255, 255, 255), Color.FromArgb(0, 255, 255, 255), 90f)) g.FillPath(sheen, p);
        }
        Centered(g, CallWords(), label, enabled ? t.OnPrimary : t.DisabledText, callBox);
        using (var p = Round(meetingBox, F(Ltg.RadiusControl))) {
          using (var fb = new SolidBrush(hoverBox == meetingBox ? t.Subtle : t.Surface)) g.FillPath(fb, p);
          using (var bp = new Pen(hoverBox == meetingBox ? t.ControlStrong : t.Divider, Math.Max(1f, scale))) g.DrawPath(bp, p);
        }
        Centered(g, "New meeting", label, t.Heading, meetingBox);
        if (hoverBox == cancelBox) using (var p = Round(cancelBox, F(Ltg.RadiusControl))) using (var fb = new SolidBrush(t.Subtle)) g.FillPath(fb, p);
        Centered(g, "Cancel", label, t.Heading, cancelBox);
        if (keyboard && focus < -1) {
          var fbx = focus == -2 ? callBox : focus == -3 ? meetingBox : cancelBox;
          using (var p = Round(new RectangleF(fbx.X - F(3), fbx.Y - F(3), fbx.Width + F(6), fbx.Height + F(6)), F(Ltg.RadiusControl + 2))) using (var fp = new Pen(t.Focus, Math.Max(2f, 2f * scale))) g.DrawPath(fp, p);
        }
        // A hairline round the dialog where Windows draws no rounded frame (Windows 10).
        using (var edge = new Pen(t.Dark ? t.Divider : Color.FromArgb(60, 16, 43, 70), 1f)) g.DrawRectangle(edge, 0, 0, w - 1, h - 1);
      }
    }
    void Centered(Graphics g, string words, Font f, Color c, Rectangle box) {
      var sz = g.MeasureString(words, f);
      using (var b = new SolidBrush(c)) g.DrawString(words, f, b, box.X + (box.Width - sz.Width) / 2f, box.Y + (box.Height - sz.Height) / 2f);
    }
    static string Initials(string name) {
      var parts = name.Split(new[] { ' ' }, StringSplitOptions.RemoveEmptyEntries);
      if (parts.Length == 0) return "?";
      string a = parts[0].Substring(0, 1), b = parts.Length > 1 && char.IsLetter(parts[parts.Length - 1][0]) ? parts[parts.Length - 1].Substring(0, 1) : "";
      return (a + b).ToUpperInvariant();
    }

    void Finish(string answer) { Answer = answer; Close(); }
    void Call() {
      if (Count() == 0) return;
      var chosen = new System.Collections.Generic.List<string>();
      for (int i = 0; i < picked.Length; i++) if (picked[i]) chosen.Add(ids[i]);
      Finish("call|" + string.Join(",", chosen.ToArray()));
    }

    protected override void OnMouseMove(MouseEventArgs e) {
      base.OnMouseMove(e);
      if (dragging) { Left += e.X - dragFrom.X; Top += e.Y - dragFrom.Y; return; }
      int row = RowAt(e.Location);
      var box = closeBox.Contains(e.Location) ? closeBox : callBox.Contains(e.Location) && Count() > 0 ? callBox : meetingBox.Contains(e.Location) ? meetingBox : cancelBox.Contains(e.Location) ? cancelBox : Rectangle.Empty;
      if (row != hoverRow || box != hoverBox) { hoverRow = row; hoverBox = box; Cursor = row >= 0 || !box.IsEmpty ? Cursors.Hand : Cursors.Default; Invalidate(); }
    }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); if (hoverRow >= 0 || !hoverBox.IsEmpty) { hoverRow = -1; hoverBox = Rectangle.Empty; Invalidate(); } }
    protected override void OnMouseDown(MouseEventArgs e) {
      base.OnMouseDown(e);
      if (e.Button == MouseButtons.Left && e.Y < head && !closeBox.Contains(e.Location)) { dragging = true; dragFrom = e.Location; }
    }
    protected override void OnMouseUp(MouseEventArgs e) {
      base.OnMouseUp(e);
      if (dragging) { dragging = false; return; }
      if (e.Button != MouseButtons.Left) return;
      keyboard = false;
      int row = RowAt(e.Location);
      if (row >= 0) { focus = row; Toggle(row); }
      else if (closeBox.Contains(e.Location) || cancelBox.Contains(e.Location)) Finish("cancel");
      else if (meetingBox.Contains(e.Location)) Finish("new");
      else if (callBox.Contains(e.Location)) Call();
    }
    protected override void OnMouseWheel(MouseEventArgs e) {
      base.OnMouseWheel(e);
      int max = Math.Max(0, total - View());
      scroll = Math.Max(0, Math.Min(max, scroll - Math.Sign(e.Delta) * rowH));
      hoverRow = RowAt(e.Location); Invalidate();
    }
    protected override bool ProcessCmdKey(ref Message msg, Keys key) {
      keyboard = true;
      int[] order = new int[names.Length + 3];
      for (int i = 0; i < names.Length; i++) order[i] = i;
      order[names.Length] = -4; order[names.Length + 1] = -3; order[names.Length + 2] = -2;  // Cancel, New meeting, Call
      int at = Array.IndexOf(order, focus); if (at < 0) at = 0;
      switch (key) {
        case Keys.Escape: Finish("cancel"); return true;
        case Keys.Enter:
          if (focus == -4) Finish("cancel"); else if (focus == -3) Finish("new"); else if (Count() > 0) Call(); else if (focus >= 0) Toggle(focus);
          return true;
        case Keys.Space: if (focus >= 0) Toggle(focus); else if (focus == -4) Finish("cancel"); else if (focus == -3) Finish("new"); else Call(); return true;
        case Keys.Down: if (focus >= 0) { int nx = focus + 1; while (nx < names.Length && kinds[nx] == 'h') nx++; if (nx < names.Length) { focus = nx; ScrollTo(focus); } } Invalidate(); return true;
        case Keys.Up: if (focus > 0) { int pv = focus - 1; while (pv >= 0 && kinds[pv] == 'h') pv--; if (pv >= 0) { focus = pv; ScrollTo(focus); } } Invalidate(); return true;
        case Keys.Tab: case Keys.Tab | Keys.Shift: {
          // Tab: from the list to Cancel, New meeting, Call, and back to the list.
          bool back = (key & Keys.Shift) != 0;
          int firstButton = names.Length;
          int firstRow = Array.FindIndex(kinds, k => k != 'h');
          if (focus >= 0) at = back ? order.Length - 1 : firstButton;
          else { at += back ? -1 : 1; if (at < firstButton) at = back && firstRow >= 0 ? firstRow : order.Length - 1; if (at >= order.Length) at = firstRow >= 0 ? firstRow : firstButton; }
          focus = order[at]; if (focus >= 0) ScrollTo(focus);
          Invalidate(); return true;
        }
      }
      return base.ProcessCmdKey(ref msg, key);
    }
  }

  /// <summary>
  /// A meeting call ringing: the ring plays, then Smokey asks out loud whether to answer and listens for a
  /// yes or a no (Windows speech, a few words only, nothing leaves the PC). Heard says what was said.
  /// The ring goes on while it listens; a click on Answer or Decline works the whole time.
  /// </summary>
  public class Ringer {
    public static readonly string[] Yes = { "yes", "yeah", "yep", "yes please", "sure", "answer", "answer it", "answer the call", "pick up", "pick it up", "okay", "ok", "join" };
    public static readonly string[] No = { "no", "nope", "no thanks", "decline", "decline it", "not now", "later", "ignore it", "I'm busy" };
    System.Media.SoundPlayer player;
    System.Speech.Synthesis.SpeechSynthesizer voice;
    System.Speech.Recognition.SpeechRecognitionEngine ears;
    readonly Timer timer = new Timer { Interval = 3500 };
    string question = "", sound = "";
    bool on;
    /// <summary>"answer" or "decline" once heard; null until then.</summary>
    public volatile string Heard;
    /// <summary>Why it couldn't listen (no recogniser, no microphone), or "".</summary>
    public string Problem = "";
    public Ringer() { timer.Tick += (s, e) => { timer.Stop(); Ask(); }; }
    /// <summary>Rings; with a question, asks it after a few seconds and listens. An empty question only rings (Smokey is busy talking).</summary>
    public void Start(string question, string soundFile) {
      Stop();
      on = true; Heard = null; Problem = ""; this.question = question ?? ""; sound = soundFile ?? "";
      Ring();
      if (this.question.Length > 0) timer.Start();
    }
    void Ring() {
      try {
        if (sound.Length > 0 && System.IO.File.Exists(sound)) { if (player == null) player = new System.Media.SoundPlayer(sound); player.PlayLooping(); }
        else System.Media.SystemSounds.Asterisk.Play();
      } catch { }
    }
    void Ask() {
      if (!on) return;
      try { if (player != null) player.Stop(); } catch { }
      try {
        if (voice == null) {
          voice = new System.Speech.Synthesis.SpeechSynthesizer();
          voice.SetOutputToDefaultAudioDevice();
          voice.SpeakCompleted += (s, e) => { if (on) { Listen(); Ring(); } };
        }
        voice.SpeakAsync(question);
      } catch (Exception ex) { Problem = ex.Message; Listen(); Ring(); }
    }
    void Listen() {
      if (!on || ears != null) return;
      try {
        ears = new System.Speech.Recognition.SpeechRecognitionEngine();
        var words = new System.Speech.Recognition.Choices();
        words.Add(Yes); words.Add(No);
        ears.LoadGrammar(new System.Speech.Recognition.Grammar(new System.Speech.Recognition.GrammarBuilder(words)));
        ears.SetInputToDefaultAudioDevice();
        ears.SpeechRecognized += (s, e) => {
          if (!on || e.Result == null || e.Result.Confidence < 0.6f) return;
          Heard = Array.IndexOf(Yes, e.Result.Text) >= 0 ? "answer" : "decline";
        };
        ears.RecognizeAsync(System.Speech.Recognition.RecognizeMode.Multiple);
      } catch (Exception ex) { Problem = ex.Message; if (ears != null) { try { ears.Dispose(); } catch { } } ears = null; }
    }
    /// <summary>Stops the ring, the question and the listening.</summary>
    public void Stop() {
      on = false; timer.Stop();
      try { if (player != null) player.Stop(); } catch { }
      try { if (voice != null) voice.SpeakAsyncCancelAll(); } catch { }
      if (ears != null) { var e = ears; ears = null; try { e.RecognizeAsyncCancel(); e.Dispose(); } catch { } }
    }
  }

  /// <summary>
  /// Mutes the PC's microphones the way the Windows volume mixer does (Core Audio endpoint mute), so whatever is
  /// recording, Smokey's page included, gets silence at once; no focus, no network. Only devices that weren't
  /// already muted are muted, and their ids are returned so exactly those are unmuted later.
  /// </summary>
  public static class Mic {
    [ComImport, Guid("BCDE0395-E52F-467C-8E3D-C4579291692E")] class Enumerator { }
    [Guid("A95664D2-9614-4F35-A746-DE8DB63617E6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceEnumerator {
      int EnumAudioEndpoints(int dataFlow, int stateMask, out IMMDeviceCollection devices);
      int GetDefaultAudioEndpoint(int dataFlow, int role, out IMMDevice endpoint);
      int GetDevice([MarshalAs(UnmanagedType.LPWStr)] string id, out IMMDevice device);
    }
    [Guid("0BD7A1BE-7A1A-44DB-8397-CC5392387B5E"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDeviceCollection { int GetCount(out uint count); int Item(uint index, out IMMDevice device); }
    [Guid("D666063F-1587-4E43-81F1-B948E807363F"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IMMDevice {
      int Activate(ref Guid iid, int clsCtx, IntPtr activationParams, [MarshalAs(UnmanagedType.IUnknown)] out object iface);
      int OpenPropertyStore(int access, out IntPtr properties);
      int GetId([MarshalAs(UnmanagedType.LPWStr)] out string id);
    }
    [Guid("5CDF2C82-841E-4546-9722-0CF74078229A"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioEndpointVolume {
      int RegisterControlChangeNotify(IntPtr notify); int UnregisterControlChangeNotify(IntPtr notify);
      int GetChannelCount(out uint count);
      int SetMasterVolumeLevel(float level, ref Guid context); int SetMasterVolumeLevelScalar(float level, ref Guid context);
      int GetMasterVolumeLevel(out float level); int GetMasterVolumeLevelScalar(out float level);
      int SetChannelVolumeLevel(uint channel, float level, ref Guid context); int SetChannelVolumeLevelScalar(uint channel, float level, ref Guid context);
      int GetChannelVolumeLevel(uint channel, out float level); int GetChannelVolumeLevelScalar(uint channel, out float level);
      int SetMute([MarshalAs(UnmanagedType.Bool)] bool mute, ref Guid context);
      int GetMute([MarshalAs(UnmanagedType.Bool)] out bool mute);
    }
    static IAudioEndpointVolume Volume(IMMDevice d) {
      var iid = typeof(IAudioEndpointVolume).GUID; object o;
      Marshal.ThrowExceptionForHR(d.Activate(ref iid, 23 /* CLSCTX_ALL */, IntPtr.Zero, out o));
      return (IAudioEndpointVolume)o;
    }
    static IMMDeviceEnumerator Devices() { return (IMMDeviceEnumerator)new Enumerator(); }
    /// <summary>How many recording devices are working right now.</summary>
    public static int Count() {
      IMMDeviceCollection all; Marshal.ThrowExceptionForHR(Devices().EnumAudioEndpoints(1 /* capture */, 1 /* active */, out all));
      uint n; all.GetCount(out n); return (int)n;
    }
    /// <summary>Mutes every working recording device that isn't muted; returns the ids it muted.</summary>
    public static string[] MuteAll() {
      var done = new System.Collections.Generic.List<string>();
      IMMDeviceCollection all; Marshal.ThrowExceptionForHR(Devices().EnumAudioEndpoints(1, 1, out all));
      uint n; all.GetCount(out n);
      var ctx = Guid.Empty;
      for (uint i = 0; i < n; i++) {
        try {
          IMMDevice d; all.Item(i, out d);
          string id; d.GetId(out id);
          var v = Volume(d); bool was; v.GetMute(out was);
          if (was) continue;
          Marshal.ThrowExceptionForHR(v.SetMute(true, ref ctx));
          bool now; v.GetMute(out now);
          if (now) done.Add(id);
        } catch { }
      }
      return done.ToArray();
    }
    /// <summary>Unmutes exactly these devices (the ones MuteAll muted); returns how many it unmuted.</summary>
    public static int Unmute(string[] ids) {
      int count = 0; var ctx = Guid.Empty;
      foreach (var id in ids ?? new string[0]) {
        if (string.IsNullOrEmpty(id)) continue;
        try { IMMDevice d; Marshal.ThrowExceptionForHR(Devices().GetDevice(id, out d)); Marshal.ThrowExceptionForHR(Volume(d).SetMute(false, ref ctx)); count++; } catch { }
      }
      return count;
    }
    /// <summary>Whether this device is muted (null if it's gone).</summary>
    public static bool? IsMuted(string id) {
      try { IMMDevice d; Marshal.ThrowExceptionForHR(Devices().GetDevice(id, out d)); bool m; Volume(d).GetMute(out m); return m; } catch { return null; }
    }
  }

  /// <summary>
  /// The activity window: what the listener is doing, newest at the bottom.
  /// Closing it only hides it; the listener keeps running in the tray.
  /// </summary>
  public class Activity : Form {
    readonly RichTextBox log;
    readonly Label meter;
    public Activity(string title) {
      float k; using (var g = CreateGraphics()) k = g.DpiX / 96f;
      Text = title; Width = (int)(780 * k); Height = (int)(480 * k); StartPosition = FormStartPosition.CenterScreen; ShowInTaskbar = true;
      BackColor = Color.FromArgb(12, 30, 54); Font = new Font("Segoe UI", 9.5f);
      meter = new Label { Dock = DockStyle.Bottom, Height = (int)(30 * k), ForeColor = Color.FromArgb(203, 213, 225), BackColor = Color.FromArgb(22, 48, 80), Padding = new Padding(10, 6, 10, 0), Font = new Font("Consolas", 9.5f) };
      log = new RichTextBox { Dock = DockStyle.Fill, ReadOnly = true, BorderStyle = BorderStyle.None, BackColor = Color.FromArgb(12, 30, 54), ForeColor = Color.FromArgb(226, 232, 240), Font = new Font("Consolas", 9.5f), DetectUrls = false };
      Controls.Add(log); Controls.Add(meter);
    }
    protected override void OnFormClosing(FormClosingEventArgs e) {
      if (e.CloseReason == CloseReason.UserClosing) { e.Cancel = true; Hide(); }
      base.OnFormClosing(e);
    }
    public void Add(string line, Color color) {
      if (log.TextLength > 200000) { log.Select(0, 50000); log.SelectedText = ""; }
      log.SelectionStart = log.TextLength; log.SelectionLength = 0; log.SelectionColor = color;
      log.AppendText(line + Environment.NewLine);
      log.SelectionStart = log.TextLength; log.ScrollToCaret();
    }
    public void Meter(string text) { if (meter.Text != text) meter.Text = text; }
    public void Bring() { Show(); if (WindowState == FormWindowState.Minimized) WindowState = FormWindowState.Normal; Activate(); }
  }
}
