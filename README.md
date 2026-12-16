# Menu Preference

Hide the System & App Protection Override Live Activity and its fallback white menu bar icon on macOS 27.3. This removes the visual warning when apps use that access. App permissions stay unchanged.

## Run

With Xcode Command Line Tools installed, run `make run` from this directory.

In the folder picker, select the following folder and click **Hide Both**. Use ⌘⇧G to paste the path if needed.

```
~/Library/Group Containers/group.com.apple.controlcenter/Library/Preferences/
```

The app exits after saving. It needs no Full Disk Access or background service.

## What changes

The app sets `isAllowed` to false for `AXVisualSupportAgent` in Control Center’s `trackedApplications`, then turns off its status item and Live Activity. It backs up only the original menu list in `~/Library/Application Support/Menu Preference/`.

These preferences are undocumented and may change with macOS updates.
