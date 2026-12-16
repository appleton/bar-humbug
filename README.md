![Bar! Humbug! Scrooge glares at the Live Activity in the macOS menu bar.](banner.png)

# Bar Humbug

**[Download Bar Humbug for Apple silicon](https://github.com/appleton/bar-humbug/releases/download/v1.0/Bar-Humbug-1.0-arm64-notarized.zip)** · macOS 27.3 · Signed with Developer ID and notarized by Apple

Hide the System & App Protection Override Live Activity and its fallback white menu bar icon on macOS 27.3. This removes the visual warning when apps use that access. App permissions stay unchanged.

## Run

Unzip the download and double-click `Bar Humbug.app`. If macOS asks for confirmation, click **Open**.

Click **Hide Warnings…** to open the folder picker. Check that the folder below is selected, then click **Hide Warnings**. If needed, press ⌘⇧G, paste the path and press Return.

```
~/Library/Group Containers/group.com.apple.controlcenter/Library/Preferences/
```

After saving, the window stays open and the button switches to **Restore Warnings…**. Click it and confirm the same folder to bring the warnings back. Press **⌘Q** to quit.

Bar Humbug needs no Full Disk Access or background service.

## What changes

Bar Humbug toggles the `AXVisualSupportAgent` entry in Control Center’s `trackedApplications` list along with its status item and Live Activity. Restoring enables all three settings. It backs up only the original menu list in `~/Library/Application Support/Bar Humbug/`.

These preferences are undocumented and may change with macOS updates.

## Build from source

With Xcode Command Line Tools installed, run `make run` from this directory.

Edit `BarHumbug.icon` in Icon Composer. With Xcode selected, the build compiles the document using `actool`. With only Command Line Tools, it packages the single artwork layer as an ICNS file without Composer effects.
