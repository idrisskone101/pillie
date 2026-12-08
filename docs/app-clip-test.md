# Test the App Clip on an iPhone

`PillieClip` is an App Clip that contains only the friend recorder. A friend records a reminder sound and sends it back. This guide runs the clip from Xcode on your iPhone and checks that the sound reaches you.

## Before you start

- Xcode 27 on a Mac signed in to the Pillie team (`LA7AZKLT84`).
- An iPhone on iOS 17 or later, paired with that Mac, with Developer Mode on (**Settings > Privacy & Security > Developer Mode**).
- A second device or person with the full Pillie app, to receive the sound.

## Run the clip

1. Open `Pillie/Pillie.xcodeproj` from this worktree in Xcode 27.
2. In the scheme menu in the toolbar, choose **PillieClip**.
3. In the run destination menu next to it, choose your iPhone.
4. Choose **Product > Run**.

The scheme sets `_XCAppClipURL` to the default App Clip link, so the clip starts as if someone opened that link. No App Clip card appears when you run from Xcode. This is expected.

## First run: signing

Automatic signing registers the App ID `com.idrisskone.pillie.Clip` with the App Clip capability the first time you build to a device. If the build stops on a signing error:

1. Select the project in the navigator, then the **PillieClip** target.
2. Open the **Signing & Capabilities** tab.
3. Make sure **Automatically manage signing** is on and the team is the Pillie team.
4. If Xcode shows a **Try Again** button, click it. Then run again.

If the iPhone says the developer is not trusted, trust the developer certificate on the iPhone (the VPN & Device Management screen in Settings), then run again.

## Record and send

1. Tap **Start recording**.
2. Allow the microphone when iOS asks.
3. Record a few seconds, then pick the best part.
4. Tap **Send it back**.

## What to check

Write down the result of each check:

1. **Share sheet.** Does the share sheet appear after **Send it back**?
2. **Messages.** Does Messages show in the share sheet? Pick a contact who has Pillie. Does the file `My sound.m4a` send?
3. **Open in Pillie.** On the receiving iPhone, open the file in Messages and share it to **Pillie** ("Open in Pillie"). Does the full Pillie app open the sound on **Pick the best part**? Custom sounds are Pillie+, so a free account sees the upsell.

After you close the share sheet, the clip shows **Sent? You're done.** with **Record another**. The clip has no Close button.

## Remove the clip

Do one of these:

- Run the full **Pillie** scheme on the same iPhone. The full app replaces its App Clip.
- If the clip shows in the App Library, touch and hold it and delete it.
- Turn App Clips off: **Settings > Screen Time > Content & Privacy Restrictions > Content Restrictions > App Clips > Don't Allow**. This deletes every App Clip on the iPhone. Set it back to **Allow** afterwards. ([Apple Support](https://support.apple.com/en-us/102093))

iOS also removes an unused App Clip after 30 days.

## What you cannot test yet

The default App Clip link is `https://appclip.apple.com/id?p=com.idrisskone.pillie.Clip` (`PillieAppStore.clipURL`). It works only after App Store review approves a version that contains the clip and that version is live. Until then:

- The link opens nothing.
- The App Clip card cannot be seen.
- The invite message still sends the App Store link.

To see the App Clip card before release, register a local experience on the iPhone (**Settings > Developer > Local Experiences**) and open it from a QR code. See [Testing the launch experience of your App Clip](https://developer.apple.com/documentation/appclip/testing-the-launch-experience-of-your-app-clip).

The full app opens the recorder when it receives that link. The `IncomingLinkTests` unit tests cover this.
