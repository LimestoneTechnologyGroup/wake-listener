using System;
using System.Collections.Concurrent;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace WakeUi {
  /// <summary>
  /// The floating Smokey button: a rounded pill drawn into a per-pixel-alpha
  /// (layered) window, so its edges are smooth and it never flickers. It only
  /// redraws when what it shows changes. What you do with it comes out as
  /// events: "start", "stop", "front", "activity", "menu", "moved|x,y",
  /// "expanded|1" or "expanded|0" (the arrow opens and closes the larger view),
  /// "notice" (the notice strip at the bottom was clicked: install or retry an update, or join the meeting that's on),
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
    Color dot = Color.FromArgb(251, 191, 36);
    int level = -1;
    float scale = 1f;
    // The larger view's links (a line "words<tab>https://..." shows the words and a "Join" to click).
    readonly System.Collections.Generic.List<System.Collections.Generic.KeyValuePair<Rectangle, string>> links = new System.Collections.Generic.List<System.Collections.Generic.KeyValuePair<Rectangle, string>>();
    Rectangle answerBox = Rectangle.Empty, declineBox = Rectangle.Empty, videoBox = Rectangle.Empty;
    string ringing = "";
    bool videoShown;
    Rectangle actionBox = Rectangle.Empty, arrowBox = Rectangle.Empty, noticeBox = Rectangle.Empty, micBox = Rectangle.Empty, closeBox = Rectangle.Empty, windowBox = Rectangle.Empty;
    bool micShown, muted, mini;
    readonly ToolTip tip = new ToolTip { InitialDelay = 400, ShowAlways = true };
    string tipText = "";
    string shape = "ring", notice = "", noticeKind = "";
    /// <summary>The running version, drawn small after the status word.</summary>
    public string Version = "";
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
    /// <summary>A line along the bottom that stays until cleared: kind "update" (click installs), "updating",
    /// "updated", "failed" (click retries), "alert" (a SmokeMonitor incident) or "" for a plain note.</summary>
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

    // The state's shape, in the dot's colour, centred on (cx, cy).
    void DrawShape(Graphics g, string kind, Color c, float cx, float cy) {
      float r = S(6);
      using (var b = new SolidBrush(c))
      using (var pen = new Pen(c, Math.Max(2f, 2.2f * scale))) {
        switch (kind) {
          case "circle": g.FillEllipse(b, cx - r, cy - r, 2 * r, 2 * r); break;
          case "oncall": g.FillEllipse(b, cx - r * 0.6f, cy - r * 0.6f, 1.2f * r, 1.2f * r); g.DrawEllipse(pen, cx - r - S(1), cy - r - S(1), 2 * r + S(2), 2 * r + S(2)); break;
          case "pause": g.FillRectangle(b, cx - r * 0.85f, cy - r, r * 0.6f, 2 * r); g.FillRectangle(b, cx + r * 0.25f, cy - r, r * 0.6f, 2 * r); break;
          case "warning":
            g.FillPolygon(b, new[] { new PointF(cx, cy - r - S(1)), new PointF(cx + r + S(1), cy + r), new PointF(cx - r - S(1), cy + r) });
            using (var mark = new Pen(Color.FromArgb(22, 48, 80), Math.Max(1.5f, 1.8f * scale))) { g.DrawLine(mark, cx, cy - r * 0.35f, cx, cy + r * 0.25f); g.DrawLine(mark, cx, cy + r * 0.55f, cx, cy + r * 0.7f); }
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
          default: g.DrawEllipse(pen, cx - r + S(1), cy - r + S(1), 2 * r - S(2), 2 * r - S(2)); break;  // ring
        }
      }
    }

    // A microphone, crossed out when slashed.
    void DrawMic(Graphics g, float cx, float cy, float r, Color c, bool slashed) {
      using (var b = new SolidBrush(c))
      using (var pen = new Pen(c, Math.Max(1.5f, 1.7f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round }) {
        using (var body = Round(new RectangleF(cx - r * 0.38f, cy - r, r * 0.76f, r * 1.25f), r * 0.38f)) g.FillPath(b, body);
        g.DrawArc(pen, cx - r * 0.7f, cy - r * 0.55f, r * 1.4f, r * 1.2f, 0, 180);
        g.DrawLine(pen, cx, cy + r * 0.65f, cx, cy + r);
        g.DrawLine(pen, cx - r * 0.4f, cy + r, cx + r * 0.4f, cy + r);
        if (slashed) {
          using (var gap = new Pen(Color.FromArgb(22, 48, 80), Math.Max(3.5f, 4f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round }) g.DrawLine(gap, cx - r * 0.95f, cy - r * 0.95f, cx + r * 0.95f, cy + r * 0.95f);
          g.DrawLine(pen, cx - r * 0.95f, cy - r * 0.95f, cx + r * 0.95f, cy + r * 0.95f);
        }
      }
    }
    // The round microphone button: filled and crossed out while muted.
    void DrawMicButton(Graphics g, Rectangle box) {
      using (var ring = new SolidBrush(muted ? Color.FromArgb(251, 191, 36) : Color.FromArgb(50, 148, 163, 184))) g.FillEllipse(ring, box);
      var c = muted ? Color.FromArgb(22, 48, 80) : Color.White;
      float cx = box.X + box.Width / 2f, cy = box.Y + box.Height / 2f, r = box.Width * 0.27f;
      using (var b = new SolidBrush(c))
      using (var pen = new Pen(c, Math.Max(1.5f, 1.6f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round }) {
        using (var body = Round(new RectangleF(cx - r * 0.38f, cy - r, r * 0.76f, r * 1.25f), r * 0.38f)) g.FillPath(b, body);
        g.DrawArc(pen, cx - r * 0.7f, cy - r * 0.55f, r * 1.4f, r * 1.2f, 0, 180);
        g.DrawLine(pen, cx, cy + r * 0.65f, cx, cy + r);
        if (muted) {
          using (var gap = new Pen(Color.FromArgb(251, 191, 36), Math.Max(3.5f, 4f * scale)) { StartCap = LineCap.Round }) g.DrawLine(gap, cx - r, cy - r, cx + r, cy + r);
          g.DrawLine(pen, cx - r, cy - r, cx + r, cy + r);
        }
      }
    }

    int S(float v) { return (int)Math.Round(v * scale); }

    // The small chip it becomes when hidden during a call: the state and the microphone button. Click it to show the button again.
    void RenderMini() {
      int w = S(176), h = S(46);
      using (var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb))
      using (var g = Graphics.FromImage(bmp)) {
        g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
        g.Clear(Color.Transparent);
        using (var path = Round(new RectangleF(0.5f, 0.5f, w - 1, h - 1), S(23)))
        using (var fill = new LinearGradientBrush(new Point(0, 0), new Point(0, h), Color.FromArgb(242, 22, 48, 80), Color.FromArgb(242, 12, 30, 54)))
        using (var edge = new Pen(Color.FromArgb(90, 148, 163, 184), Math.Max(1, scale))) { g.FillPath(fill, path); g.DrawPath(edge, path); }
        using (var halo = new SolidBrush(Color.FromArgb(60, dot))) g.FillEllipse(halo, S(10), S(13), S(20), S(20));
        DrawShape(g, shape, dot, S(20), S(23));
        using (var tf = new Font("Segoe UI Semibold", 9.5f * 96f / 72f * scale, GraphicsUnit.Pixel))
        using (var sf = new Font("Segoe UI", 8f * 96f / 72f * scale, GraphicsUnit.Pixel))
        using (var dim = new SolidBrush(Color.FromArgb(203, 213, 225))) {
          var one = new StringFormat { Trimming = StringTrimming.EllipsisCharacter, FormatFlags = StringFormatFlags.NoWrap };
          g.DrawString(title, tf, Brushes.White, S(36), S(4));
          g.DrawString(status, sf, dim, new RectangleF(S(37), S(23), w - S(86), S(18)), one);
        }
        micBox = micShown ? new Rectangle(w - S(40), S(9), S(28), S(28)) : Rectangle.Empty;
        if (micShown) DrawMicButton(g, micBox);
        actionBox = arrowBox = noticeBox = closeBox = windowBox = Rectangle.Empty;
        Apply(bmp);
      }
    }

    public void Render() {
      if (!IsHandleCreated) CreateHandle();
      if (mini && ringing.Length == 0) { RenderMini(); return; }
      {
        // Drawn in pixels at the screen's DPI, so it's sharp on a scaled display.
        var lines = Expanded ? details.Split(new[] { '\n' }, StringSplitOptions.RemoveEmptyEntries) : new string[0];
        bool showInfo = !Expanded && info.Length > 0;
        // Room for the x, and for the microphone button during a call.
        int w = S((Expanded ? 320 : showInfo ? 270 : 240) + 30 + (micShown ? 64 : 0) + (ringing.Length > 0 ? 110 : 0) + (videoShown && ringing.Length == 0 ? 32 : 0));
        int h = Expanded ? S(58) + lines.Length * S(19) + S(10) : S(showInfo ? 66 : 50);
        int top = h;  // where the notice strip starts
        // The notice wraps to a second line rather than cutting off what it says.
        int noticeLines = 0;
        if (notice.Length > 0) {
          using (var tmp = new Bitmap(1, 1)) using (var mg = Graphics.FromImage(tmp))
          using (var nf = new Font("Segoe UI Semibold", 9f * 96f / 72f * scale, GraphicsUnit.Pixel))
            noticeLines = Math.Min(3, (int)Math.Ceiling(mg.MeasureString("!  " + notice, nf).Width * 1.1f / (w - S(30))));
          noticeLines = Math.Max(1, noticeLines);
          h += S(30) + (noticeLines - 1) * S(16);
        }
        bool twoLines = noticeLines > 1;
        using (var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb))
        using (var g = Graphics.FromImage(bmp)) {
          g.SmoothingMode = SmoothingMode.AntiAlias; g.TextRenderingHint = TextRenderingHint.AntiAliasGridFit;
          g.Clear(Color.Transparent);
          using (var path = Round(new RectangleF(0.5f, 0.5f, w - 1, h - 1), S(14)))
          using (var fill = new LinearGradientBrush(new Point(0, 0), new Point(0, h), Color.FromArgb(242, 22, 48, 80), Color.FromArgb(242, 12, 30, 54)))
          using (var edge = new Pen(Color.FromArgb(90, 148, 163, 184), Math.Max(1, scale))) { g.FillPath(fill, path); g.DrawPath(edge, path); }
          // The status dot, with a soft halo.
          using (var halo = new SolidBrush(Color.FromArgb(60, dot))) g.FillEllipse(halo, S(12), S(15), S(20), S(20));
          DrawShape(g, shape, dot, S(22), S(25));
          using (var tf = new Font("Segoe UI Semibold", 10.5f * 96f / 72f * scale, GraphicsUnit.Pixel))
          using (var sf = new Font("Segoe UI", 8.75f * 96f / 72f * scale, GraphicsUnit.Pixel))
          using (var bf = new Font("Segoe UI Semibold", 9f * 96f / 72f * scale, GraphicsUnit.Pixel)) {
            g.DrawString(title, tf, Brushes.White, S(38), S(5));
            using (var muted = new SolidBrush(Color.FromArgb(203, 213, 225))) {
              g.DrawString(status, sf, muted, S(39), S(26));
              if (Version.Length > 0)
                using (var vf = new Font("Segoe UI", 7.5f * 96f / 72f * scale, GraphicsUnit.Pixel))
                using (var dim = new SolidBrush(Color.FromArgb(148, 163, 184)))
                  g.DrawString(Version, vf, dim, S(39) + g.MeasureString(status, sf).Width + S(4), S(28));
              var one = new StringFormat { Trimming = StringTrimming.EllipsisCharacter, FormatFlags = StringFormatFlags.NoWrap };
              if (showInfo) g.DrawString(info, sf, muted, new RectangleF(S(14), S(45), w - S(24), S(18)), one);
              // The larger view: a rule, then each line (headings in small capitals).
              if (Expanded) {
                using (var rule = new Pen(Color.FromArgb(60, 148, 163, 184), Math.Max(1, scale))) g.DrawLine(rule, S(14), S(50), w - S(14), S(50));
                using (var hf = new Font("Segoe UI Semibold", 7.5f * 96f / 72f * scale, GraphicsUnit.Pixel))
                using (var head = new SolidBrush(Color.FromArgb(148, 163, 184)))
                using (var body = new SolidBrush(Color.FromArgb(226, 232, 240))) {
                  float y = S(56);
                  links.Clear();
                  foreach (var raw in lines) {
                    if (raw.StartsWith("#")) g.DrawString(raw.Substring(1).Trim().ToUpperInvariant(), hf, head, new RectangleF(S(14), y + S(3), w - S(28), S(18)), one);
                    else {
                      int tab = raw.IndexOf('	');
                      string text = tab < 0 ? raw : raw.Substring(0, tab), url = tab < 0 ? "" : raw.Substring(tab + 1).Trim();
                      bool link = url.StartsWith("https://", StringComparison.OrdinalIgnoreCase);
                      int room = 0;
                      if (link)
                        using (var lf = new Font("Segoe UI Semibold", 8.75f * 96f / 72f * scale, FontStyle.Underline, GraphicsUnit.Pixel))
                        using (var lb = new SolidBrush(Color.FromArgb(147, 197, 253))) {
                          // A word (underlined) as well as a colour, so it reads as a link without colour.
                          var size = g.MeasureString("Join", lf);
                          room = (int)size.Width + S(8);
                          int lx = w - S(14) - (int)size.Width;
                          g.DrawString("Join", lf, lb, lx, y);
                          links.Add(new System.Collections.Generic.KeyValuePair<Rectangle, string>(new Rectangle(lx - S(4), (int)y - S(2), (int)size.Width + S(8), S(21)), url));
                        }
                      g.DrawString(text, sf, body, new RectangleF(S(18), y, w - S(32) - room, S(19)), one);
                    }
                    y += S(19);
                  }
                }
              }
            }
            // The notice strip: a symbol and words as well as a colour, so it reads without colour.
            noticeBox = Rectangle.Empty;
            if (notice.Length > 0) {
              var box = new Rectangle(S(8), top, w - S(16), S(24) + (noticeLines - 1) * S(16));
              Color tint; string mark;
              switch (noticeKind) {
                case "update": tint = Color.FromArgb(37, 99, 235); mark = "\u2193"; break;       // down arrow
                case "updating": tint = Color.FromArgb(161, 98, 7); mark = "\u21BB"; break;      // circling arrow
                case "updated": tint = Color.FromArgb(21, 128, 61); mark = "\u2713"; break;      // tick
                case "failed": tint = Color.FromArgb(185, 28, 28); mark = "!"; break;
                case "alert": tint = Color.FromArgb(185, 28, 28); mark = "\u26A0"; break;       // warning sign
                case "meeting": tint = Color.FromArgb(14, 116, 144); mark = "\u25B6"; break;    // play triangle: a meeting to join
                default: tint = Color.FromArgb(71, 85, 105); mark = "\u2022"; break;
              }
              using (var np = Round(box, S(8))) using (var nb = new SolidBrush(tint)) g.FillPath(nb, np);
              var wrap = new StringFormat { Trimming = StringTrimming.EllipsisWord, LineAlignment = StringAlignment.Center };
              if (!twoLines) wrap.FormatFlags = StringFormatFlags.NoWrap;
              g.DrawString(mark + "  " + notice, bf, Brushes.White, new RectangleF(box.X + S(8), box.Y + S(1), box.Width - S(14), box.Height - S(2)), wrap);
              if (noticeKind == "update" || noticeKind == "failed" || noticeKind == "meeting") noticeBox = box;
            }
            // The mic level, a thin bar under the title, while listening.
            if (level >= 0) {
              using (var track = new SolidBrush(Color.FromArgb(70, 148, 163, 184))) g.FillRectangle(track, S(92), S(14), S(40), S(3));
              using (var b = new SolidBrush(dot)) g.FillRectangle(b, S(92), S(14), S(40) * Math.Min(100, level) / 100, S(3));
            }
            // The x that hides the button (from the menu, or the chip during a call, it comes back).
            closeBox = new Rectangle(w - S(10) - S(22), S(14), S(22), S(22));
            using (var ring = new SolidBrush(Color.FromArgb(36, 148, 163, 184))) g.FillEllipse(ring, closeBox);
            using (var pen = new Pen(Color.FromArgb(203, 213, 225), Math.Max(1.5f, 1.5f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round }) {
              float cx = closeBox.X + closeBox.Width / 2f, cy = closeBox.Y + closeBox.Height / 2f, d = S(4);
              g.DrawLine(pen, cx - d, cy - d, cx + d, cy + d); g.DrawLine(pen, cx - d, cy + d, cx + d, cy - d);
            }
            // The Start or Stop button.
            actionBox = Rectangle.Empty;
            if (action.Length > 0) {
              var size = g.MeasureString(action, bf);
              actionBox = new Rectangle(closeBox.X - S(6) - (int)size.Width - S(20), S(11), (int)size.Width + S(20), S(28));
              var stop = action == "Stop" || action == "Hang up";
              using (var p = Round(actionBox, S(14)))
              using (var b = new SolidBrush(stop ? Color.FromArgb(190, 18, 60) : Color.FromArgb(234, 88, 12))) g.FillPath(b, p);
              g.DrawString(action, bf, Brushes.White, actionBox.X + S(10), actionBox.Y + (actionBox.Height - size.Height) / 2);
            }
            // A meeting call ringing: Answer and Decline, words as well as colours.
            answerBox = declineBox = Rectangle.Empty;
            if (ringing.Length > 0) {
              actionBox = Rectangle.Empty;
              var ans = g.MeasureString("Answer", bf); var dec = g.MeasureString("Decline", bf);
              answerBox = new Rectangle(closeBox.X - S(6) - (int)ans.Width - S(20), S(11), (int)ans.Width + S(20), S(28));
              declineBox = new Rectangle(answerBox.X - S(6) - (int)dec.Width - S(20), S(11), (int)dec.Width + S(20), S(28));
              using (var p = Round(answerBox, S(14))) using (var b = new SolidBrush(Color.FromArgb(21, 128, 61))) g.FillPath(b, p);
              using (var p = Round(declineBox, S(14))) using (var b = new SolidBrush(Color.FromArgb(190, 18, 60))) g.FillPath(b, p);
              g.DrawString("Answer", bf, Brushes.White, answerBox.X + S(10), answerBox.Y + (answerBox.Height - ans.Height) / 2);
              g.DrawString("Decline", bf, Brushes.White, declineBox.X + S(10), declineBox.Y + (declineBox.Height - dec.Height) / 2);
            }
            // The microphone button, during a call.
            int right = !declineBox.IsEmpty ? declineBox.X - S(6) : actionBox.IsEmpty ? closeBox.X - S(6) : actionBox.X - S(6);
            micBox = Rectangle.Empty;
            if (micShown) { micBox = new Rectangle(right - S(26), S(12), S(26), S(26)); DrawMicButton(g, micBox); right = micBox.X - S(6); }
            // The button for Smokey's window (the Ask chat, phone-sized), during a call: shows it, or tucks it away.
            windowBox = Rectangle.Empty;
            if (micShown) {
              windowBox = new Rectangle(right - S(26), S(12), S(26), S(26));
              using (var ring = new SolidBrush(Color.FromArgb(50, 148, 163, 184))) g.FillEllipse(ring, windowBox);
              using (var pen = new Pen(Color.White, Math.Max(1.4f, 1.5f * scale))) {
                float cx = windowBox.X + windowBox.Width / 2f, cy = windowBox.Y + windowBox.Height / 2f;
                using (var phone = Round(new RectangleF(cx - S(4.5f), cy - S(7), S(9), S(14)), S(2))) g.DrawPath(pen, phone);
                g.DrawLine(pen, cx - S(1.5f), cy + S(4.5f), cx + S(1.5f), cy + S(4.5f));
              }
              right = windowBox.X - S(6);
            }
            // The camera button: start a video call (a teammate picker, or a meeting on its own).
            videoBox = Rectangle.Empty;
            if (videoShown && ringing.Length == 0) {
              videoBox = new Rectangle(right - S(26), S(12), S(26), S(26));
              using (var ring = new SolidBrush(Color.FromArgb(50, 148, 163, 184))) g.FillEllipse(ring, videoBox);
              using (var pen = new Pen(Color.White, Math.Max(1.4f, 1.5f * scale)) { LineJoin = LineJoin.Round }) {
                float cx = videoBox.X + videoBox.Width / 2f, cy = videoBox.Y + videoBox.Height / 2f;
                using (var body = Round(new RectangleF(cx - S(7), cy - S(4.5f), S(9.5f), S(9)), S(2))) g.DrawPath(pen, body);
                g.DrawPolygon(pen, new[] { new PointF(cx + S(3.5f), cy - S(1.5f)), new PointF(cx + S(7), cy - S(4)), new PointF(cx + S(7), cy + S(4)), new PointF(cx + S(3.5f), cy + S(1.5f)) });
              }
              right = videoBox.X - S(6);
            }
            // The arrow that opens and closes the larger view.
            arrowBox = new Rectangle(right - S(26), S(12), S(26), S(26));
            using (var ring = new SolidBrush(Color.FromArgb(50, 148, 163, 184))) g.FillEllipse(ring, arrowBox);
            using (var pen = new Pen(Color.White, Math.Max(1.5f, 1.6f * scale)) { StartCap = LineCap.Round, EndCap = LineCap.Round }) {
              float cx = arrowBox.X + arrowBox.Width / 2f, cy = arrowBox.Y + arrowBox.Height / 2f, d = S(4);
              if (Expanded) g.DrawLines(pen, new[] { new PointF(cx - d, cy + d / 2), new PointF(cx, cy - d / 2), new PointF(cx + d, cy + d / 2) });
              else g.DrawLines(pen, new[] { new PointF(cx - d, cy - d / 2), new PointF(cx, cy + d / 2), new PointF(cx + d, cy - d / 2) });
            }
          }
          Apply(bmp);
        }
      }
    }

    static GraphicsPath Round(RectangleF r, float radius) {
      var p = new GraphicsPath(); float d = radius * 2;
      p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
      p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90); p.CloseFigure();
      return p;
    }

    /// <summary>The last picture drawn (for the self-test).</summary>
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
      if (actionBox.Contains(p)) return action == "Stop" ? "End the conversation" : action == "Hang up" ? "Hang up: leave the meeting (its window closes)" : "Talk to Smokey";
      return "";
    }
    protected override void OnMouseMove(MouseEventArgs e) {
      if (!down) { var t = TipAt(e.Location); if (t != tipText) { tipText = t; tip.SetToolTip(this, t); } return; }
      if (!dragging && Math.Abs(e.X - downAt.X) + Math.Abs(e.Y - downAt.Y) > S(4)) dragging = true;
      if (dragging) { Left += e.X - downAt.X; Top += e.Y - downAt.Y; }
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
      else if (arrowBox.Contains(e.Location)) { Expanded = !Expanded; Clicks.Enqueue("expanded|" + (Expanded ? "1" : "0")); Render(); }
      else Clicks.Enqueue("front");
    }
    string LinkAt(Point p) {
      foreach (var l in links) if (l.Key.Contains(p)) return l.Value;
      return null;
    }
    protected override void OnMouseDoubleClick(MouseEventArgs e) {
      if (e.Button == MouseButtons.Left && !mini && !actionBox.Contains(e.Location) && !arrowBox.Contains(e.Location) && !noticeBox.Contains(e.Location) && !micBox.Contains(e.Location) && !closeBox.Contains(e.Location) && !windowBox.Contains(e.Location) && !answerBox.Contains(e.Location) && !declineBox.Contains(e.Location) && !videoBox.Contains(e.Location)) Clicks.Enqueue("activity");
    }
  }

  /// <summary>
  /// The Video call picker: tick the teammates to ring and choose Call, or New meeting for one on its own.
  /// Answers "call|id,id", "new" or "cancel". Words on every button; Enter calls, Esc cancels.
  /// </summary>
  public static class CallPicker {
    public static string Pick(string[] names, string[] ids, int x, int y) {
      using (var f = new Form()) {
        f.Text = "Video call"; f.FormBorderStyle = FormBorderStyle.FixedDialog; f.MaximizeBox = false; f.MinimizeBox = false;
        f.StartPosition = FormStartPosition.Manual; f.TopMost = true; f.ShowInTaskbar = true; f.AutoScaleMode = AutoScaleMode.Dpi;
        f.Font = new Font("Segoe UI", 10f); f.ClientSize = new Size(300, 356);
        var label = new Label { Text = "Who or which room should Smokey ring?", Left = 12, Top = 10, Width = 276, Height = 22 };
        var list = new CheckedListBox { Left = 12, Top = 36, Width = 276, Height = 222, CheckOnClick = true, IntegralHeight = false, AccessibleName = "Teammates and rooms to ring" };
        list.Items.AddRange(names);
        var call = new Button { Text = "Call", Left = 12, Top = 268, Width = 86, Height = 32, Enabled = false };
        var meeting = new Button { Text = "New meeting", Left = 104, Top = 268, Width = 110, Height = 32 };
        var cancel = new Button { Text = "Cancel", Left = 220, Top = 268, Width = 68, Height = 32, DialogResult = DialogResult.Cancel };
        var note = new Label { Text = names.Length == 0 ? "No teammates or rooms to ring: start a new meeting instead." : "New meeting rings nobody; ring people from inside it.", Left = 12, Top = 306, Width = 276, Height = 44, ForeColor = SystemColors.GrayText };
        string answer = "cancel";
        list.ItemCheck += (o, e) => { int n = list.CheckedItems.Count + (e.NewValue == CheckState.Checked ? 1 : -1); call.Enabled = n > 0; call.Text = n > 1 ? "Call " + n : "Call"; };
        call.Click += (o, e) => {
          var picked = new System.Collections.Generic.List<string>();
          foreach (int i in list.CheckedIndices) picked.Add(ids[i]);
          answer = "call|" + string.Join(",", picked.ToArray()); f.Close();
        };
        meeting.Click += (o, e) => { answer = "new"; f.Close(); };
        f.Controls.AddRange(new Control[] { label, list, call, meeting, cancel, note });
        f.AcceptButton = call; f.CancelButton = cancel;
        var area = Screen.FromPoint(new Point(x, y)).WorkingArea;
        f.Left = Math.Max(area.Left, Math.Min(x, area.Right - f.Width)); f.Top = Math.Max(area.Top, Math.Min(y, area.Bottom - f.Height));
        f.Shown += (o, e) => { f.Activate(); list.Focus(); };
        f.ShowDialog();
        return answer;
      }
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
