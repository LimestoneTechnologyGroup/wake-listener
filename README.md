# Wake listener

Say **"hey Smokey"** and your Project Check-in assistant opens and starts talking. ("hey Tyrone", the assistant's old name, still works for a few weeks, since 6.7.)

Since 6.5 it listens in **two stages, the way smart speakers do**. A small keyword spotter ([sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx)) catches anything like the phrase, a voice detector passes on every short burst of speech, and since 6.6 detectors trained on the phrases themselves listen too. A speech-to-text model ([Moonshine](https://github.com/moonshine-ai/moonshine)) then checks the words before Smokey opens. It runs on your PC; nothing is sent anywhere.

## Install

1. Download the latest version from **[Releases](https://github.com/LimestoneTechnologyGroup/wake-listener/releases/latest)**: the file named with its version, such as `WakeListener-6.9.0.zip` (`WakeListener.zip` there is the same file). Right-click it, **Extract All**, and put the folder somewhere it can stay, such as Documents. (From 6.1 on it updates itself. Updating from an older version by hand: Quit from the tray first, then extract over the same folder.)
2. Double-click **Start wake listener.cmd**. (If Windows asks about running it, choose **Run**.)
3. **First run: it sets up the engine** (a few minutes, once, needs the internet). The activity window shows each step:
   - Python: it uses yours (3.11 to 3.14), or installs Python 3.12 from python.org for your Windows account only, through winget;
   - its own Python environment and the engine's packages (sherpa-onnx, sounddevice, numpy, sentencepiece, onnxruntime), in `%LOCALAPPDATA%\WakeListener`;
   - three models from sherpa-onnx's releases (the 17 MB keyword spotter, the 106 MB speech-to-text check and a 0.2 MB voice detector) and two from openWakeWord's (2.4 MB, the trained detector's front end), each checked against its SHA-256 before it's used. Updating downloads whatever's new once.
4. Say **"hey Smokey"**: an Edge app window opens on the assistant and the voice starts. The first time, allow the microphone for the site, and sign in if asked.

**Floating Smokey** stays on top of every window, above the clock to start with:
- a word and a shape (never colour alone; since 6.8) say how Smokey is: a filled circle **Sleeping** (waiting for "hey Smokey", with a small bar that moves with your voice), a circle in a ring **On a call** (only while a conversation is actually connected), a ring **Connecting**, **Starting** or **Setting up**, two bars **Paused**, a down arrow **Updating to 6.8.1...**, a warning triangle **No microphone** (Windows has no recording device: it picks one up within a few seconds of it appearing) or **Engine stopped** (there's a microphone, but the listening engine failed: the activity window says why, and it keeps retrying). The version it's running is the small number after the word;
- a strip along the bottom when something needs you (since 6.8): **Update available: 6.8.1. Click here to install it.**, **Updating to 6.8.1... not listening for a minute.**, **Updated to 6.8.1.** (for two minutes), or **Update to 6.8.1 didn't install**, why, and that the old version is still running (click it to try again). With **Show SmokeMonitor alerts** on, an open incident shows there too ("SmokeMonitor: Kitchen site is down (Critical) since 2:05 PM"), and the larger view lists every open one under a SmokeMonitor heading, or "All clear". Updates come first, since they need you;
- **High priority, always first** (since 6.13): your open High to-dos lead the line under the button ("High: Call about Sambo's Nuts (+1)", "(late)" where it is overdue) and the larger view's first section, whatever you chose to show. With none, nothing is added.
- **the arrow** next to Start/Stop opens a **larger view**: each item you chose under its own heading, in full (today's to-dos with the late ones marked, your Kitchen orders, your meetings, your last talk with what was done). **Meetings** (since 6.12) lists every meeting in the next 24 hours, one under way included ("Now"), each on one line with its time and title and a **Join** to click when it has a Teams or other online link; with none in the next 24 hours, the next 3. The small button shows the first one and how many more ("Next: Chamber Breakfast 7:30 AM (+2)"). Click it again to go back to the small button; it remembers which you like;
- **Start** opens Smokey; **Stop** ends the conversation for sure (since 6.9): the listener tells Project Check-in, and the page ends it within a second or two exactly as End discussion does (Smokey stops talking, the call is saved, the microphone is let go and the window closes), with the window hidden or shown, while connecting or mid-sentence. The button says **Stopping...** meanwhile. If the page hasn't ended it after 4 seconds, the listener closes the window it opened, and the app saves the call from ElevenLabs instead. It never closes a window it didn't open;
- **Off during meeting** (since 6.26): while a Smokey Meet meeting is going on on this PC, in any browser window (not only one the listener opened), "hey Smokey" is off and the microphone is let go, so people in the meeting saying it don't open Smokey here. The button says **Off during meeting** (two bars). It counts only once you're in the call (the page's title starts "On a call" and ends "Meeting"), not in the lobby, and listening comes back by itself a moment after you leave. A meeting in a background tab isn't seen: Windows only shows a window's front tab;
- **Mute** (since 6.10): during a call a **microphone button** sits beside Stop. Click it and Smokey stops hearing you while the call carries on: the button turns amber with the microphone crossed out, and the status says **Muted**. Click it again to unmute. It mutes your PC's microphones the way Windows' own mute does, so it works straight away with Smokey's window hidden or shown. Only microphones that weren't already muted are muted, and exactly those are unmuted when you click again, when the call ends, when you Quit, or the next time the listener starts if it stopped mid-call;
- **Hide** (since 6.10): the **x** hides the floating button, small or large view. While a call is on, a small **Smokey** chip stays in its place with the state (On a call or Muted) and the microphone button; click the chip to bring the whole button back. With nothing running it stays hidden until you **click the tray icon** (or choose Show floating button from the tray menu). It stays hidden after a restart until you bring it back;
- under it, what you choose from **Show on the button**: to-dos due today, Kitchen orders, your meetings, your last talk with Smokey. The first time, **click the button** (or right-click > Show on the button > Connect to Project Check-in): a Project Check-in page opens, you press **Connect**, and it hands the listener a key on this PC. The key is kept encrypted for your Windows account only, and you can revoke it on the Datalink page. (Or paste a key yourself: right-click > Show on the button > Paste a key instead.);
- **Smokey's window** (since 6.11) is the **Ask chat**, phone-sized (about 400 x 820) at the right above the floating button, with **Talk here** already on: what he sends while talking (links, findings, files) appears in the same thread as he speaks, with the call's controls in the box (status, time left, Mute, End discussion, the mic level). It stays **on top** of other windows (untick "Keep Smokey's window on top" on the menu), and it remembers where you put it and its size. Its title bar: **maximise** for the full app (the sidebar comes back, the call goes on), restore for phone-sized again, **minimise** to go back to just the floating button (the call goes on). During a call the floating button has a **window button** (a phone shape) beside the microphone that shows it or tucks it away; a click on the button itself does the same. (Closing his window with its X still ends the conversation.) "Hide Smokey's window while he talks" on the menu brings back the old way: just the floating button while he talks;
- **double-click** it for the activity window, **drag** it anywhere (it remembers where), **right-click** it for the menu.

**It looks like a Limestone product** (since 6.19): the button and its larger view follow the Limestone design system. The header is the navy navigation gradient (as the sidebar is drawn), the list sits on the white working surface, and the one orange is **Start**. Section headings are in sentence case ("Due today · 7 · 3 late"); late to-dos carry a **Late** badge instead of "(late)"; meetings show their time in a column (**Now** as a badge) with a **Join** button; SmokeMonitor items lead with their severity (**Major**, **Minor**) and a shape. Notices (updates, a meeting that's on, a SmokeMonitor incident) are a banner with a symbol and words, not a red slab. It has rounded corners and a soft shadow, uses Segoe UI Variable (Windows 11) or Segoe UI at the system's type sizes, and follows Windows' light or dark app setting (dark is the system's Dusk Neutral). Every button and link is where it was and does what it did; a click is still the only way to answer a call. See it with sample items: `WakeListener.ps1 -Preview` (add `-Theme light` or `-Theme dark`, or `-Save file.png` for a picture).

The **activity window** (what it's doing, with a live mic meter) is hidden until you double-click Floating Smokey or choose it from the menu. Closing it only hides it; the listener keeps running.

It also runs as a **tray icon** by the clock. Hover it to see the microphone and the last time it opened. Right-click it (or the floating button) to:
- show the activity window (microphone, live level meter, and each time it hears the phrase),
- pause,
- hide or show the floating button,
- set the **sensitivity** (low, normal, high; it remembers your choice),
- **He missed me just now**: keeps the last 8 seconds of sound (in `%LOCALAPPDATA%\WakeListener\missed`, on this PC only), with the words it heard in them, so it can be tuned to your voice and room,
- **Open what he heard**: `heard.log`, every time it opened and every close call it turned down, with the words it heard (never your other talk),
- open the assistant now,
- set up the engine again,
- check for updates,
- **Show SmokeMonitor alerts** (off unless you turn it on): open incidents and outages from SmokeMonitor on the button, read once a minute with the same key as your day, and cleared when they resolve. It only shows them: no sound or flashing, since SmokeMonitor already messages and calls for alerts,
- quit.

**Updates install themselves** (since 6.1): on start and every 6 hours (since 6.8; one small request to GitHub) it checks for a newer release, checks the download's SHA-256, installs it over these files and starts again. The button shows each step (above). Never while the assistant is open: it waits until it closes. Listening stops for the minute an update takes. To install only when you click, add a line `auto-update=no` to `%LOCALAPPDATA%\WakeListener\settings.txt`: the button then shows "Update available" until you click it, and "Check for updates" on the menu still works.

**Meeting calls ring here** (since 6.14, once connected): when a teammate calls you from Project Check-in (Meet, a person's page, or "call Zack" to their Smokey), the button rings: it shows "Peyton Hall is calling" with **Answer** and **Decline**, and plays a ring. Only a click on **Answer** answers it (since 6.18.3 there's no spoken yes or no, and no PC answers by itself: the spoken yes was set off by background noise and the ring); unanswered, it becomes a missed call. Answering opens the meeting in its own window; the button then says In a meeting. A call you answer or decline in a browser stops ringing here too, and one nobody answers shows as a missed call in your Smokey chat. It asks Project Check-in every 4 seconds with the same key.

**Start a video call from here** (since 6.15, once connected): the **camera button** beside the arrow opens a short picker of your teammates. Tick one or more and choose **Call**: Project Check-in starts a meeting, rings each of them (their button rings as above), and the meeting opens here in its own window, the same one answering uses; the button then says In a meeting. **New meeting** starts one without ringing anybody (ring people from inside it). Asking Smokey works too, by voice or in the chat ("call Peyton", "start a video call with Peyton and Caleb", "start a meeting"): the meeting he starts opens here on its own, once. Nobody is rung unless you choose Call or ask Smokey. The camera button hides while a call rings or a meeting is open. Needs Project Check-in from 3 Dec 2026 or later (it adds the meet endpoint).

**The Video call picker looks like Limestone too** (since 6.20): a navy header with the title and an **x**; each teammate is a large row with their initials, and each room a row with a screen and "Room · whose" under its name (no "Room:" prefix). A ticked box and a tinted row show who is chosen. **Call** (it counts, "Call 2") is the one main button, with **New meeting** beside it and **Cancel** as plain text. Every word fits at 100%, 125% and 150% display scaling, the list scrolls past seven rows, and it follows Windows' light or dark setting. Keyboard: Up and Down, Space ticks, Tab to the buttons, Enter calls, Esc cancels. See it with `WakeListener.ps1 -Preview -Picker` (it rings nobody).

**Meeting rooms in the Video call picker** (since 6.21): the picker groups its rows under **Meeting rooms**, **People** and **People's PCs**. A meeting room (a meeting-space PC's space) shows a screen and how it stands, **Free** or **In a meeting · 2 in**. Tick one room and choose **Join room**: you go into that room's call, its screen joins by itself, and anyone else you ticked is rung into the same call. A room is never rung and never pulled out of its own call, and only one room can be ticked. Someone's own PC shows whose it is ("GROZA · Your PC", "Peyton's PC"), so it isn't mistaken for a room. Needs Project Check-in from 4 Dec 2026 (it lists the rooms); with an older one, the picker shows people and PCs as before.

**Appearance** (since 6.22): right-click the tray icon > **Appearance** > **System (follows Windows)**, **Light** or **Dark**. It covers the floating Smokey, his panel and the Video call picker. System is the default and follows Windows' light or dark apps setting, switching within a few seconds when Windows does. The choice is saved as the `appearance` setting.

**Meeting rooms menu** (since 6.22; called meeting spaces before 6.22.1): **Make this a meeting room** now reads the team's spaces in the background (every two minutes, and again when the menu opens), so the menu opens at once with the list. If they can't be read, it says why and what to do (for example "Couldn't reach Project Check-in: check you're online, then try again", or that Smokey's key was refused) and offers **Try again**. Before 6.22 it read the spaces while the menu opened, with only five seconds to answer, and any failure showed "Couldn't read the spaces just now". In 6.22.1: a read that doesn't answer gives up after 15 seconds (6.22.0 could wait for good on one that never answered, and every later read queued behind it, so the menu stayed on "Reading the spaces…"), **Try again** always starts a fresh read, and each read is written to the activity log ("Meeting rooms read in 180 ms: …" or why it failed).

**Click a row to open it** (since 6.23): in the larger view, clicking a to-do under **High priority** or **Due today** opens that to-do's page in Project Check-in, **…and 5 more** opens the To-do page, and a meeting opens in Outlook (or Project Check-in's calendar when Outlook gives no link). **Join** still joins. Project Check-in pages open the way the listener opens Project Check-in (its own app window with the default edge-app, else the browser). Rows show a hand pointer and a lighter row under the pointer. Needs Project Check-in from 4 Dec 2026 (it sends where each row goes); with an older one the rows just don't click.

**SmokeMonitor rows open too** (since 6.23.1): clicking an alert opens that incident's page in SmokeMonitor (a warning opens its check), and clicking the **SmokeMonitor** heading opens the incidents list. **All clear** shows only when nothing is open and nothing is a warning: with warnings only, the heading says "1 warning". Needs Project Check-in from 4 Dec 2026.

**Meeting rooms menu, fixed for real** (6.23.1): the submenu is now rebuilt from the timer while it's closed, whenever the list changes. 6.22 to 6.23.0 rebuilt it in its own Popup, which swaps in a new submenu after Windows has already taken the old one to show, so it kept what it was built with at start ("Reading the meeting rooms…", and before 6.22 "Couldn't read the spaces just now") whatever the read brought.

**Self-check of the running app** (6.23.1): with `WAKE_LISTENER_FAKE_MIC=1` and `WAKE_LISTENER_SELFCHECK=<file>`, the real tray app runs for about 40 seconds, opens its menus the way Windows does, reads back what Windows would show (the meeting rooms menu before and after Try again, Appearance), writes the panel's rows with their links and the Video call picker's groups, clicks the panel's rows (written down, not opened), and quits. Nothing is rung, opened or sent.

**Rooms and devices** (since 6.16): each PC running the wake listener is a device others can call, named from the tray menu (**This PC's name for calls**, for example Conference Room; the PC's own name until you set one). While it's on, it shows in everyone's camera-button picker (as "Room: Conference Room (Zack's)"), on the Meet page, and to Smokey ("call the conference room"). Calling a device rings only that PC; calling a person still rings all their PCs and pages, and stops everywhere once one answers. You can call your own other PC (your desk to the conference room). A PC made a meeting space (below) is only that space: it's left out of every call list and can't be called (this replaced 6.16's **Answer calls by itself**). Each PC remembers its own camera, microphone and speaker for meetings; if the one it used is unplugged, the default is used and a short notice says so. While a meeting is open the button shows **Hang up**, which closes the meeting window. Needs Project Check-in from 3 Dec 2026 (afternoon) or later.

**Meetings on now** (since 6.17): while a team meeting is going on, the button shows it on its strip ("Meeting on: TRAMS meeting (3 in). Click to join."); clicking the strip opens it in the same app window as answering a call. The larger view lists every meeting on now, who is in it and for how long. Nothing shows while this PC is in a meeting or ringing. Needs Project Check-in from 3 Dec 2026 (evening) or later.

**Meeting spaces** (since 6.18): Project Check-in has persistent meeting spaces (General, Conference Room, World Headquarters, and any the team adds), each at a fixed link. On the tray menu, **Make this a meeting room** picks one for this PC (or **Not a meeting room**). The PC then sits ready in it: when anyone joins that space, it joins by itself as the room, with its remembered camera, microphone and speaker; when everyone else has left, it leaves and the call window closes. It is only that space: it drops out of everyone's call lists (camera-button picker, Meet page, Smokey), nobody can call it, and it never rings or answers, not even calls to its owner. Asking Smokey to "call the conference room" takes you into that space instead, and the PC joins. Its meeting window opens maximized, with its title bar and the taskbar still showing (not full screen; 6.24.0), and stays above other windows while it's in the space; **Smaller window** in the meeting puts it back in a smaller window until **Fill the screen**. Choosing **Not a meeting room** makes it callable again. Calls between people still ring their other PCs and pages. Needs Project Check-in from 3 Dec 2026 (night) or later; 6.18.1 for "only that space".

While the assistant is open it lets go of the microphone, and takes it back when the assistant closes.

**Start with Windows:** press Win+R, type `shell:startup`, press Enter, and put a shortcut to **Start wake listener.cmd** in that folder.

**Which version you have:** it's at the top of the right-click menu, and in the tray icon's hover text.

**Stop:** right-click the tray icon > Quit.

## Getting the best from it

- **Use the microphone over USB, not Bluetooth, if it has both.** While a Bluetooth headset or speakerphone has its mic on, it sends narrowband, phone-call-quality sound, which loses much of what the engine listens for. Over USB it sends full-quality sound. The activity window says so when the microphone looks like Bluetooth.
- **It misses you:** right after, choose **He missed me just now** from the menu. Then set the sensitivity to **High** if it keeps happening.
- **It opens on other talk:** set it to **Low**.
- Say it the way you'd say "Alexa": "hey Smokey", then a short pause.

## Settings

At the top of `WakeListener.ps1` (open it in Notepad):
- the phrase (two or three words work best),
- the page it opens and the browser,
- the starting sensitivity,
- the assistant window title it watches for.

Quit from the tray and start it again after a change.

## Check it without a microphone

```
powershell -ExecutionPolicy Bypass -File WakeListener.ps1 -Test
```

It also draws the floating button in both themes, small and larger. To look at it, `-Preview` shows it on screen with sample items (nothing else starts; its x closes it).

Windows' own voices say "hey Smokey" and "hey Tyrone" at different speeds, some over loud music, and other things that come close ("we drove through the Smoky Mountains", "Smokey is the Tennessee mascot", "the smoke detector is beeping", "hey Mikey", "Tyrone called about the permit", "my brother Tyrone", "hey there Ron", "hey Tony", "high tone"). Each recording goes through the engine the way the microphone's sound does: the phrase must open, the others mustn't. The engine has to be set up first, by starting the listener once.

How each version compares, on 81 "hey Tyrone" recordings and 420 near misses (three Windows voices, three speeds, sound made to match each room):

| Sound | 6.4 caught | 6.5 caught | 6.6 caught | False opens, 6.4 / 6.5 / 6.6 |
|---|---|---|---|---|
| Close to the mic | 93% | 99% | 100% | 3 / 3 / 3 |
| Bluetooth (phone quality) | 88% | 99% | 100% | 1 / 1 / 1 |
| Across a room | 49% | 80% | 83% | 6 / 5 / 6 |
| Over music | 67% | 94% | 93% | 3 / 3 / 3 |
| Across a room, with music | 26% | 60% | 78% | 4 / 4 / 5 |
| Another room | 4% | 21% | 23% | 1 / 2 / 2 |

The false opens all come from the 240 deliberately close phrases ("hey Tyrion", "hey, tie the rope", "hey Cairo"). None came from the 180 everyday ones. 6.7 listens for both names and scores the same on "hey Tyrone".

"Hey Smokey" in 6.7, on the same kind of test (81 recordings; 180 everyday phrases, including "we drove through the Smoky Mountains", "Smokey is the Tennessee mascot" and "the smoke detector is beeping"; 240 deliberately close ones such as "hey Spooky", "hey, smoke it", "hey Monkey", "hey, it's Smokey's turn"):

| Sound | Caught | False opens (everyday / close) |
|---|---|---|
| Close to the mic | 98% | 0 / 0 |
| Bluetooth (phone quality) | 90% | 0 / 5 |
| Across a room | 68% | 0 / 7 |
| Over music | 98% | 0 / 6 |
| Across a room, with music | 63% | 0 / 10 |
| Another room | 27% | 1 / 2 |

"Smokey" is nearly an everyday word, so it's held to stricter rules than "Tyrone": the words must say "hey" (or "hi", "hello", "okay") right before it, spelled like the name ("Smoky", "Smokie", and "smoking", which speech-to-text often writes for it), and the name alone at the start of a sentence never counts. That keeps "the Smoky Mountains" and the mascot quiet, at the cost of fewer catches across a room than "hey Tyrone".

## How it works

- `WakeListener.ps1` is the tray app: it follows the default microphone, starts `listen.py`, reads what it prints, opens the assistant, and hands the microphone over while the assistant is open.
- `listen.py` reads the microphone (sounddevice) and evens out the level (slow automatic gain, so quiet or far-off talk is brought up). Three things listen to it:
  - **the spotter as before 6.5** (sherpa-onnx keyword spotting on the phrase's own spelling): opens unless the check's words are plainly something else;
  - **the spotter set loose**, with sound-alike spellings of the name ("tie rone", "ty ron"): opens if the check's words have the name (or near it) at the start;
  - **the trained detectors** (6.6, below; one per name since 6.7): when one scores the sound as its phrase, the check runs, and opens only if the words hold a greeting right before the name ("Tyrone's report is late" and "hey, it's Tyrone's turn" don't);
  - **the voice detector** (Silero): every short burst of speech is checked, and opens only if the words clearly hold "hey" or "hi" right before the name. This catches the times the spotter misses.
- **The check** is Moonshine's base English model: it turns the last couple of seconds into words in about 40 ms. Names come out spelled many ways ("Tyron", "Detyrone", "Hey, chiron"), so the words are compared by a rough sound key, and everyday words run together ("try one") don't count.
- The sensitivity sets how loose the spotters are, how high the trained detector must score and how close the words must be.

**The trained detectors** (`hey_smokey.onnx` and `hey_tyrone.onnx`, 0.9 MB each, shipped with it) is built the [openWakeWord](https://github.com/dscripka/openWakeWord) way: a mel spectrogram and Google's speech embedding model (`melspectrogram.onnx`, `embedding_model.onnx`, both frozen, downloaded at setup from openWakeWord's v0.5.1 release rather than kept here), then a small network per name, each trained here on about 20,000 synthetic "hey Smokey"s or "hey Tyrone"s (1,000+ voices from Piper and Kokoro, in made-up rooms, over noise and music, at Bluetooth quality) against 95 hours of LibriSpeech audiobook speech (CC BY 4.0) and 12,000 near misses. On 4.7 hours of held-out speech it scores high about once an hour on its own, which is why it never opens without the check. It's what lifts "across a room, with music" from 60% to 78%. Every 80 ms it costs a few milliseconds of CPU.

Earlier versions:
- **6.0 to 6.4** used the keyword spotter alone. Good up close, but it missed most of the time across a room or over music.
- **5.x** compared the microphone's sound with recordings of your voice. That couldn't cope with distance, music or a Bluetooth mic.
- **Up to 4.x** used Windows' speech recognizers. They were inaccurate with a headset and, in the background, stopped hearing after the first call.

## Why not an exe

1.0.0 and 1.1.0 were a small unsigned tray exe. Windows Defender flagged a downloaded copy (`Behavior:Win32/Persistence.A!ml`, then `Trojan:Win32/Wacatac.H!ml`), as it often does with new unsigned programs that use the microphone. The script does the same job inside Windows' own signed PowerShell, with the engine in Python. The exe source (`WakeListener.cs`, `build.ps1`) is kept for when it can be code-signed.

## Claude relay (ClaudeRelay.ps1)

Connects Smokey to your Claude Code threads. Run it on the PC where the Claude desktop app runs your threads, which may not be the PC with the wake listener (for example a desktop you reach over Remote Desktop). Download: the `relay-v…` release (ClaudeRelay.zip), not the wake listener's.

**What's going on.** Every two minutes it reads the desktop app's session files on that PC and sends Project Check-in the list: each thread's name, folder, whether it's working, waiting on you or done, its last report and what it needs from you.

**Jobs: the Smokey thread (3.0).** Every Claude Code job you ask Smokey to send goes to one Claude Code thread on the PC, the Smokey thread. Smokey reads each job back and sends it only after you say yes. On the PC:

- The Smokey thread is one Claude Code session in its own folder (`%LOCALAPPDATA%\ClaudeRelay\tyrone`, the folder it was first made in, kept so the thread carries on; `smokey` on a new install), outside your projects. Each job picks the same session up again (`--resume`), one job at a time, so it remembers the jobs before it. `-Doctor` shows its session.
- It only dispatches, so every change goes on a branch (3.1): even a one-line change goes to a subthread. A job with separate parts gets one subthread per part: it writes a small file into `%LOCALAPPDATA%\ClaudeRelay\spawn` and the relay starts each one, up to 5 at once (more wait their turn). It can stop one it doesn't need with a `stop-<id>.json` file there.
- Each subthread runs in its own git worktree of one project (`<project>\.claude\worktrees\smokey-<id>`; `tyrone-<id>` for ones made before 4.3, with a junction to the project's own `node_modules` since 3.5, so checks that name a package by path work there too; the junction is removed before the worktree), on its own branch (`tyrone/<name>-<id>`). Since 3.2 it runs the project's checks (typecheck, unit tests, lint) and commits on its branch when they pass: it may run `npm run test/typecheck/lint/check`, `npm test`, `npx tsc/vitest/eslint`, `npx playwright test`, `node --check`, `pytest`, and `git status/diff/log/show/add/commit`, and nothing else (never push, merge, switch branches, deploy or delete). When it finishes, the relay commits anything it left uncommitted (marked so), removes the worktree and keeps the branch (or deletes it if nothing changed). Its result names the branch, the number of commits and how the checks went. Nothing is merged into a main branch; that's yours to do, or to ask for. A project without git gets one subthread at a time.
- Going live (3.3): in project-checkin, a subthread that committed with its checks passing goes live on its own. The relay itself does it, not Claude (subthreads still can't push): in a fresh copy of `origin/main` it merges the branch, runs `npm run typecheck` and `npm test` on the merged code, opens a pull request into `main` that merges itself once **Pull request checks** passes (since 4.5; nobody has to approve it, and it uses the GitHub sign-in git already has on this PC), starts `ltg-dev-deploy` on the devbox and waits until the new commit shows as live. One at a time per project. Your Smokey chat is told when it starts and how it ended (live with the commit, or why not: a clash, a failed check, a refused push), and Talk shows each step meanwhile. If anything fails, `main` doesn't change, a pull request it opened is closed, and the work stays on its branch; one still waiting on its checks after 30 minutes is left open. Other projects stay on their branch until they get go-live steps (`$GoLive` in the script).
- Merged by hand (4.1): every two minutes the relay also checks each `smokey/` branch (`tyrone/` for ones made before 4.4.1) against GitHub and the devbox. A branch is **merged** when its last commit is in `origin/main`'s history, or **copied** when a commit on main names its last commit or the branch (as hand-merged copies do: "... from 3c991fc"), or has the same changes commit for commit. One on main is checked against the deploy branch and the commit `ltg-dev-deploy status` says is live. A subthread that didn't go live on its own gets a `merged.json` (merged, or live with the deploy commit), so Smokey's job list and your chat say it's merged, then live on dev, instead of "didn't go live"; a build merged by hand can be undone like any live one. The whole branch list goes with the live report, so Smokey can say which branches are merged into main and which aren't. `-Branches` runs the check once and prints it.
- Copies and dropped jobs (4.2): a commit on main with the branch's last commit message, word for word, also counts as a copy. A job that couldn't go live whose branch was later deleted (here and on GitHub) without reaching main gets a `merged.json` saying it was **dropped**, so Smokey stops saying it's still on that branch.
- Dropping a build (4.4): when you drop a build that hasn't finished (the **Drop build** button on the features list, or asking Smokey), the relay stops its Claude Code run, removes its copy (work it hadn't committed is discarded), keeps its branch if it made commits of its own and deletes it if not, frees its place, and stops reporting it. Nothing is sent to the chat, and it isn't tried again. A relay before 4.4 can't drop one: the app still clears it from the list quietly, and that relay parks it after a day.
- Only your project folders: folders where a Claude Code thread has run in the last 30 days (never the app's scratch or temp folders).
- Everything runs in the background with this PC's Claude Code (the copy the desktop app keeps), with file edits allowed and any command your project hasn't already allowed refused (`--permission-mode acceptEdits`). 45 minutes at most for each. Cancelling a job on Project Check-in stops it.
- Live: while anything runs, every few seconds it sends what the Smokey thread and each subthread are doing, step by step ("Reading talk-chat.tsx", "Editing actions.ts", "Running: npm test"), and Talk shows it as it happens. Results go back to Smokey and your Smokey chat (each subthread's too), and by phone if you asked for a call back.

Setup:

1. `powershell -ExecutionPolicy Bypass -File ClaudeRelay.ps1 -Connect`, then press **Connect Claude relay** on the page that opens. The key is kept encrypted for your Windows account in `%LOCALAPPDATA%\ClaudeRelay`.
2. `powershell -ExecutionPolicy Bypass -File ClaudeRelay.ps1 -Doctor`. The desktop app signs in only its own threads, so the first time it shows one command to sign Claude Code in for jobs (`claude.exe auth login`, which opens your browser). Run that once yourself.
3. `powershell -ExecutionPolicy Bypass -File ClaudeRelay.ps1 -Install` copies it to `%LOCALAPPDATA%\ClaudeRelay` and starts it hidden at every sign-in (a scheduled task named Claude relay). Run it again after downloading a new version.

`-DryRun` shows what it would send; `-Once` sends the thread list once; `-Uninstall` removes the scheduled task. Its log is `%LOCALAPPDATA%\ClaudeRelay\relay.log`, and each job's and subthread's prompt and output are kept for a week in `%LOCALAPPDATA%\ClaudeRelay\jobs` and `\subthreads`. Revoke the key on Project Check-in's Datalink page.

Tested on 2026-11-26: Tyrone sent a Claude Code job through the relay to this PC.


## Thread driver (ThreadDriver.ps1)

Lets Smokey type into your real Claude Code threads. Say "tell the project-checkin fork thread to run the tests again": Smokey reads it back, and on your yes the Thread driver on your PC opens that thread in the Claude desktop app, types the message into its box and presses Enter, exactly as if you'd typed it. The thread works with its own settings (and shows in the app, and on your phone through Remote Control). When it finishes its turn, its answer goes back to Smokey and your chat.

It needs the Claude relay connected (it uses the relay's key) and a live screen: it waits, and Smokey says why, while the PC is locked or Remote Desktop to it is disconnected, while the thread is busy, or while there's unsent text in that thread's box (it never overwrites it). It brings the Claude app to the front while it types. It types only after the app is really in front, checks the whole message landed before pressing Enter, and never clicks anything else: it never answers a permission prompt. When a thread stops to ask, Smokey tells you, and you approve it yourself.

1. Connect the Claude relay first (above).
2. `powershell -ExecutionPolicy Bypass -File ThreadDriver.ps1 -Doctor` checks it can see the Claude app, its message box and the relay's key.
3. `powershell -ExecutionPolicy Bypass -File ThreadDriver.ps1 -Install` copies it to `%LOCALAPPDATA%\ThreadDriver` and starts it hidden at every sign-in (a scheduled task named Thread driver).

`-Type <thread id> "message"` types one message now and waits for the answer (a test). `-Uninstall` removes the scheduled task. Its log is `%LOCALAPPDATA%\ThreadDriver\driver.log`.
