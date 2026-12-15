# Testing Kizashi

## On the Mac (every day)

1. Open Godot, then open the `kizashi` project.
2. Press **F5** (or the ▶ button at the top right) to run the main scene.
3. A phone-shaped 540×960 window opens. The mouse stands in for your finger.
4. Drag the window's corner to try other screen shapes: the game stretches with `canvas_items` + `expand`.

To check that the project loads without opening the editor, run this from a terminal:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/mbo/Personal/kizashi --quit
```

## On the iPhone (once per milestone)

### One-time setup

1. Point the command line tools at Xcode (it asks for your Mac password):

   ```bash
   sudo xcode-select -s /Applications/Xcode.app
   ```

2. In Xcode, open **Settings > Accounts**, add your Apple ID, and note the **Team** it creates ("Personal Team" is enough for your own phone).
3. On the iPhone: **Settings > Privacy & Security > Developer Mode**, turn it on, and restart the phone.
4. Plug the iPhone into the Mac with a cable and tap **Trust** on the phone.

### Each time you want to test on the phone

1. In Godot: **Project > Export...**, select the **iOS** preset, and check that **Team ID** matches your Xcode team.
2. Click **Export Project**, keep the path `export/kizashi.ipa`, and untick **Export With Debug** only if you want a release build.
3. Open `export/kizashi.xcodeproj` in Xcode.
4. In Xcode, select the **kizashi** target, then **Signing & Capabilities**: tick **Automatically manage signing** and choose your team.
5. At the top of the window, pick your iPhone as the run destination and press **▶ (Run)**.
6. The first time, the phone may block the app: go to **Settings > General > VPN & Device Management**, tap your Apple ID, and tap **Trust**.

With a free Apple ID the app stops opening after 7 days; just press Run in Xcode again.

### Shortcut once it works

After the first successful run from Xcode, Godot's **Remote Deploy** button (top right of the editor, next to ▶) can install straight to the plugged-in iPhone without opening Xcode.

The `export/` folder is ignored by git and by Godot, so exports never end up in commits.
