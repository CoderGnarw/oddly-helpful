# Install guide

Five steps, then you are holding a wrench.

## 1. Download

Go to the [Releases page](https://github.com/CoderGnarw/oddly-helpful/releases).
Under the newest release, download `OddlyHelpful-Setup-vX.Y.Z.exe`.
Ignore the other files unless you enjoy checksums: `checksums.txt` just
proves your download arrived intact, and the portable zip is the same game
without an installer.

## 2. Run the installer

Double-click the setup file. On Windows 10 and 11, 64-bit.

**About the SmartScreen prompt, honestly:** the installer is unsigned in
v1, so Windows may say the publisher is unknown. That means no company paid
for a signing certificate yet, not that the file is hiding something. The
source is in this repository and every release is built by the public
workflow you can read. If you see the prompt, choose **More info**, then
**Run anyway**. Code signing is on the roadmap.

## 3. Follow the wizard

Welcome page, license page (the short version: code is MIT, game assets are
the owner's, play freely), choose a folder (the default
`C:\Program Files\OddlyHelpful` is perfect), optionally keep the desktop
shortcut ticked, install, and leave **Launch Oddly Helpful** ticked on the
finish page.

The game itself never asks for admin rights while playing. Only the
installer writes to Program Files, which is normal Windows behavior.

## 4. First launch

Click **New Game** on the title. Click once in the window to grab the mouse.
You start in your workshop. The corkboard job board is on the wall in front
of you, the notebook (Q) has a controls card, and something on the bench is
there to be picked up. Curiosity is the tutorial.

## 5. Updating, reinstalling, uninstalling

- **Updating:** download the newer setup and run it over the top. Your
  saves live in your user data folder (`AppData`), separate from the game
  folder, so updates and reinstalls never touch them.
- **Uninstalling:** Windows Settings, Apps, Oddly Helpful, Uninstall.
  Saves stay in AppData on purpose. Delete the
  `AppData\Godot\app_userdata\OddlyHelpful` folder by hand only if you
  truly want a fresh life.

## If something goes wrong

The game writes a log next to your saves when it crashes and shows a
friendly dialog, never a raw error wall. Bug reports go to GitHub Issues
with that log attached; the bug template lists exactly which file to send.
See docs/dev-setup.md for where Godot keeps those folders on each system.
