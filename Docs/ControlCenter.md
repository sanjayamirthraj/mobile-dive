# Control Center

A button that starts a call from any app and ends it. The app stays in the background, so the call begins on the screen you were on.

## Set it up

Finish setup in Mobile Dive first. Then open Control Center, tap **+**, **Add a Control** and choose **Mobile Dive**.

1. Press the button and close Control Center if it stays open.
2. Turn on the microphone and choose **Share Entire Screen**. Cancel leaves your VPN and everything else as it was.
3. Talk once the timer runs in the Live Activity.
4. End the call with the button, the Live Activity or iOS’s own sharing indicator.

The same button works on the Lock Screen and on the Action button, under Settings → Action Button → Controls. The shortcut **Start a Call** and “Hey Siri, start Mobile Dive” start a call the same way, and open the app only if setup isn’t finished.

If setup isn’t finished, a notification says so. If Mobile Dive is already on screen, it starts the call as usual.

**Replace another VPN** in Settings → Connection is on by default. A VPN that can’t carry the local connection is replaced once you have approved sharing, as in the app, and you reconnect it afterward. Turned off, the call ends with MD-32 instead.

## Ask through Siri

**Ask for Something** takes the request with it, so you don’t repeat yourself once the call is up.

- With Siri AI, say it in one sentence: “Hey Siri, ask Mobile Dive to find the restaurant Sam texted me and get directions.”
- Otherwise say “Hey Siri, ask Mobile Dive.” Siri asks what it should do, and you say it.
- In Shortcuts, add **Ask for Something** and give it text, or **Ask Each Time**. Name the shortcut what you like to say.

The sharing panel appears as for any call. Skydive gets your words as you said them once you have approved sharing, and starts on them. During a call, the same sentence passes a new request on at once. Unlike **Start a Call**, it never ends a call.

A request waits in memory for its call and nowhere else. It is dropped if you cancel the panel or the call fails, if no call starts within ten seconds of asking, and if the call is up for twenty seconds without a way to pass it on. Only that a request was passed on appears in the report, never its words.

## How it works

- **Start a Call** and **Ask for Something** are App Shortcuts and, from iOS 27.3, tools for Siri AI. Both are tools because Siri AI stops using an app’s App Shortcuts once the app has one tool. `Errand` holds a request until `FlightLive` hands it to the call as typed text.
- `DiveControls` is a WidgetKit extension with the button and the Live Activity. The intent needs an unlocked iPhone and always runs in the app, never in the extension.
- Order: sharing panel, screen and microphone samples, local route, controls, service. Nothing touches the VPN or the service before the owner approves. The microphone comes only from the approved share.
- Input starts after the same app has been in front for 280 ms without a gap, checked again right before the first command. Port searches, network changes and repairs still need the app.
- The button reads one Keychain item with the state of the call and its time. The group can’t reach the pairing or sign-in. A second item with one byte tells the app whether the button has seen the call end, so it can ask again. A state expires by itself if the app is gone.
- The Live Activity shows the state and the time, nothing from the call.
- With Speak replies on, the voice gets its audio session before the panel appears. If iOS refuses, the system voice reads instead.
- The symbol needs the three glyphs `Ultralight-S`, `Regular-S` and `Black-S`. With only `Regular-M` the button stayed blank on iOS 27.2.

For a fork, give `DiveControls` your bundle identifier with the suffix `.Controls`.
