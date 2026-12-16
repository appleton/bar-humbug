# Bar Humbug

**[Download Bar Humbug for Apple silicon](https://github.com/appleton/bar-humbug/releases/download/v0.1.1/Bar-Humbug-0.1.1-arm64-notarized.zip)** · macOS 27.3 · Signed with Developer ID and notarized by Apple

Hide the System & App Protection Override Live Activity and its fallback white menu bar icon on macOS 27.3. This removes the visual warning when apps use that access. App permissions stay unchanged.

## Run

Unzip the download and double-click `Bar Humbug.app`. If macOS asks for confirmation, click **Open**.

Click **Hide Warnings…** to open the folder picker. Check that the folder below is selected, then click **Hide Warnings**. If needed, press ⌘⇧G, paste the path and press Return.

```
~/Library/Group Containers/group.com.apple.controlcenter/Library/Preferences/
```

To bring the warnings back, reopen Bar Humbug and click **Restore Warnings…**. Confirm the same folder.

The app exits after saving. It needs no Full Disk Access or background service.

## What changes

Bar Humbug toggles the `AXVisualSupportAgent` entry in Control Center’s `trackedApplications` list along with its status item and Live Activity. Restoring enables all three settings. It backs up only the original menu list in `~/Library/Application Support/Bar Humbug/`.

These preferences are undocumented and may change with macOS updates.

## Build from source

With Xcode Command Line Tools installed, run `make run` from this directory.
