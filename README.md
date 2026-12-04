# Helpdesk Mobile

An Android and iPhone app for [Frappe Helpdesk](https://github.com/frappe/helpdesk).
Read your tickets and see how the queue is doing, from your phone.

Replying, commenting, and changing status or priority need an agent to write as,
which the app sets up when you pick one in Settings. Until then it stays read
only. See [Acting as an agent](#acting-as-an-agent).

<p>
  <img src="screenshots/dashboard.jpg" width="24%" alt="Dashboard" />
  <img src="screenshots/analytics.jpg" width="24%" alt="Analytics" />
  <img src="screenshots/ranking.jpg" width="24%" alt="Ranking" />
  <img src="screenshots/settings.jpg" width="24%" alt="Settings" />
</p>

Dashboard, analytics, agent ranking, and settings. Other people's names are
masked in these shots; the app shows them as they are.

## What you need

A Frappe Helpdesk site, and a way to authenticate against it: either an OAuth
Client record on the site, or an API key and secret from a user on it.

The account has to be a **System User** either way. Helpdesk blocks most API paths
for website users, so an agent account with a plain portal login will fail at sign
in with "Access not allowed for this URL". You can check the user type on the User
record in desk.

## Install

Download the APK from the [latest release](https://github.com/kaulith/helpdesk-mobile/releases/latest)
and open it on your phone. Android will ask you to allow installs from your
browser or file manager the first time.

The iPhone app has no download yet; build it from source (see
[Building it yourself](#building-it-yourself)). It needs iOS 18 or later.

Sideloaded Android apps do not update themselves. Two options:

- [Obtainium](https://github.com/ImranR98/Obtainium): add this repo's URL once and
  it will tell you when a new release is out.
- The app also checks the releases page on launch and shows a banner when a newer
  version exists. Tapping it opens the release page; you still install by hand.

Every release is signed with the same key, so a new version installs over the old
one and keeps your data.

## Signing in

Two ways in. Either stores its credentials on the device, in encrypted preferences
on Android and the Keychain on iPhone, and neither is sent anywhere except your site.

### With your account

Enter your site URL and tap Sign in. The authorize page opens in a browser tab and
hands you back to the app, so the app never sees your password. The exchange uses
PKCE, so there is no client secret to keep on the device.

This needs an OAuth Client on the site, once. If the site runs
[helpdesk_push](https://github.com/kaulith/helpdesk-push), a System Manager can
create it by calling `helpdesk_push.api.create_oauth_client`, and the app then
reads the client ID from the site on its own.

Otherwise create it by hand: search "OAuth Client" in desk and add one with app name
`Helpdesk Mobile`, scopes `all openid`, grant type Authorization Code, response type
Code, and token endpoint auth method `None`. Set both Redirect URIs and Default
Redirect URI to `helpdesk://oauth/callback`. The site matches Redirect URIs exactly,
so leaving it empty or adding a trailing slash fails the sign in with "Mismatching
redirect URI". The client ID is the document name, and the app asks for it on the
login screen when the site does not publish one.

<p>
  <img src="screenshots/oauth-client.png" width="80%" alt="OAuth Client form with both redirect fields set" />
</p>

Access tokens expire after an hour; the app refreshes them in the background, so
you stay signed in. Signing out revokes the token on the site.

### With an API key

Tap "Use an API key instead", then enter your site URL, API key, and API secret.

To generate the key and secret, open your User record in desk, then API Access,
then Generate Keys. The secret is shown once, so copy it before closing the dialog.

## Acting as an agent

Reads always run as the account you signed in with. Writes, meaning replies,
comments, status and priority changes, are attributed to the agent you pick in
Settings.

Picking yourself works right away, using the session you signed in with.

Picking someone else needs an API key for them, and Frappe only issues one by
replacing that agent's current secret. So the app asks first. Choose "Issue key"
if you are sure nothing else uses that agent's key, or "Read only" to browse
their tickets and get their notifications without touching it. Minting a key
needs the System Manager role.

## Notifications

Push notifications come from [helpdesk_push](https://github.com/kaulith/helpdesk-push),
a small Frappe app that watches tickets and sends through Firebase. Without it the
app still works; you just refresh by hand.

Push isn't on the iPhone app yet. It checks for new tickets in the background
instead, as often as iOS allows.

## How the code is laid out

- `shared/`: Kotlin Multiplatform module with the network, database and domain
  code both apps use.
- `android/`: the Android app, in Jetpack Compose.
- `ios/`: the iPhone app, in SwiftUI.

## Building it yourself

1. Copy `local.properties.sample` to `local.properties` and set `sdk.dir`.
2. Create a Firebase project, add an Android app for your package name, and put
   the downloaded `google-services.json` in `android/`. The file is untracked;
   `android/google-services.json.sample` shows the shape.
3. `./gradlew assembleDebug`.

For a signed release build, fill in the `release.*` keys in `local.properties`
and run `./gradlew assembleRelease`. Tagging a commit `v1.2.3` builds and
publishes the APK through GitHub Actions, and the version number comes from the
tag.

The iOS app needs a Mac with Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen),
plus the JDK and `local.properties` above, since Xcode builds the shared Kotlin
framework through Gradle:

1. `xcodegen generate --spec ios/project.yml`.
2. Open `ios/HelpdeskMobile.xcodeproj` and run the `HelpdeskMobile` scheme on a
   simulator. A phone needs your own development team set under Signing.

Nothing secret is committed. Credentials are entered at sign in, and the signing
key and Firebase config stay out of the repo.

## License

MIT. See [LICENSE](LICENSE).
