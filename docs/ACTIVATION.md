# Super Notch Free and Pro

The 2.7.8 private preview opens directly in Free. Customers can keep using the music player, battery and HUDs, Khmer date and holidays, three accent colors, a three-item shelf, Christmas and Khmer New Year. Settings → Themes offers a 15-second preview of each premium decoration once per launch. The preview leaves the saved selection intact.

Pro unlocks the complete Home layout, tab editor, all themes, live lyrics, full calendar and routines, unlimited shelf, clipboard history, downloads, recent apps, Photo Booth, Fan Studio, AI Usage, Health Monitor, custom shortcuts and advanced settings. Locked tabs show samples. Legacy SN1 licenses still work offline. A 2.7.5 online receipt needs a successful check on upgrade.

## Private preview

The service is private and unpublished. Keep the preview DMG for local review.
Online issuance and redemption require the service to be deployed and reachable
from the Mac app. No customer codes have been issued during local testing.
The 2.7.4 installer only handles the earlier offline format.

## Private dashboard

1. Double-click **Scripts/Super Notch Dashboard.command** on your Mac. Keep its Terminal window open. It starts the dashboard on this Mac only and opens a private browser session. If you close the tab, press Control-C in that Terminal and relaunch the command.
2. Click **Generate code**, choose **1 week**, **1 month** or **Lifetime**, add an optional user handle and order note, confirm and click **Copy code**. Test codes work only in **build/Private/Super Notch Local Preview.app** on the same Mac. Keep the dashboard running for activation.
3. To try the local preview, quit your usual notch first. Opening another copy may stop the current one. Open the preview directly from the Private folder. Go to **Settings → Super Notch Pro**, paste the code and click **Unlock Pro**. Return to the dashboard and click refresh. The status also updates on focus and every 30 seconds while the tab is visible. Quit the preview and reopen **/Applications/Super Notch.app** to return to the installed version.

The dashboard is a web app for the owner. Only the Mac app redeems codes. Do not give customers the launcher, localhost URL, preview app or any files from the licensing folder. The local preview has separate receipt files and a separate signing context. It cannot unlock the customer build. It uses port 48371 and requires Node 25 and the existing owner key.

Search by order note or last four characters. **View code** lets you copy an unused dashboard code again. Unused codes and notes are stored locally in the owner's private Super Notch Licensing folder. Treat the database like a sensitive file. A successful refresh clears the saved full code for each redeemed order. The service never receives the note or the full code. Codes from the separate command appear by reference only. Never use the clipboard on a shared Mac for customer codes.

## Devices and optional status sharing

The dashboard opens on **Devices**. A row represents a redeemed license, not a unique piece of hardware. If one Mac has redeemed multiple codes, there may be multiple rows. Click a row for the recorded Mac family, macOS version, app version, access, last report and most recent reported interaction. Use **View license** to open the associated customer's codes.

In Super Notch 2.7.7 or later, open **Settings → Super Notch Pro** on an activated Mac and turn on **Share device status with the license owner**. Sharing is off by default. The choice applies to that license. Turning it off stops new reports and requests removal of the stored snapshot. If offline, the app retries removal on reconnection while running. In the local preview the service must be running on that same Mac.

- **Online** means a status report arrived within the last 150 seconds. The app normally reports once per minute. The dashboard refreshes every 20 seconds while visible.
- **In use** means a click or scroll within Super Notch was reported within two minutes. **Idle** means the app checked in without recent interaction. Passive playback and other Mac activity do not count.
- **Offline** means the last report is stale. The app may be closed, the Mac may be asleep, or the service may be unreachable.
- **Unknown** means no report is available. Older versions, users who keep sharing off, and a disconnected dashboard cannot establish presence. A license check is never counted as an interaction.

The optional authenticated report carries the license digest, random installation token, generic Mac family, OS major and minor version, app version and recent interaction age or idle state. Only the latest snapshot is kept. No account name, Mac ID, serial number, keystroke, event content, screen content or activity from other apps is included. The owner manually supplies customer names and order notes. The dashboard cannot see copies of older unrestricted apps or installations on other Macs while running in local preview mode.

## Users and mistaken codes

- Add an optional **User name or handle** when issuing a code. Click **Add user** or the current name in **Codes** to edit a name or order note later. Names and notes stay on the owner Mac.
- **Users** groups codes by the name or handle you entered, ignoring capitalization. Use a distinct handle for each person. **Pending** means an unused code is available and no active license has been redeemed. **Activated** means at least one redeemed license is active. Status shows the service’s decision. The app can still have time left offline. **View codes** shows the individual purchases.
- Anonymous redeemed codes appear as separate entries identified by a code reference. An unnamed unused code remains in **Codes** until assigned or redeemed. Counts reflect these records. The app does not discover identities, track activity or request Mac IDs.
- In **Codes**, click **Delete** beside an unused code. Check the reference, customer and note, then confirm **Delete code**. The code is removed from the list, its local order is removed and saved copies become invalid. The service keeps a digest marked as deleted to prevent reuse. If redemption already succeeded, deletion is refused.
- For a misspelled name or note, edit the record directly. Changing a label does not invalidate a code.

## Access duration and license controls

- **1 week** gives seven full days from first redemption.
- **1 month** ends at the same UTC time on the corresponding date next month. If that date does not exist, it ends on the last day of that month. For example, a January 31 activation ends on February 28 or 29.
- **Lifetime** is the default and has no scheduled expiry. Both monthly and lifetime plans verify online every seven days. The app checks its signed receipt locally and attempts renewal shortly before the verification deadline. If offline after that deadline, only Free features remain until verification succeeds. The app retries and offers **Settings → Super Notch Pro → Check now**.
- Weekly and monthly codes require 2.7.8 or later. Older apps receive an update message before the service claims a new fixed-term code. Existing seven-day trial codes and lifetime purchases retain their original terms.
- Each code starts at the first successful activation. There is no automatic billing. Checking again, reinstalling with the same files or suspending access does not extend the term. Replacing a fixed-term code starts the next plan immediately without carrying over remaining time. Wait until expiry to keep all of the current term.
- On **Users**, **Suspend** pauses existing eligible codes grouped under the same local handle. **Resume** restores suspended codes in that group. Review the code count before confirming. Group actions apply to each code individually. Check the list after an interrupted action. Issuing a new code later does not automatically suspend it.
- On **Codes**, suspend or resume a single redeemed code, or choose **Revoke** to end that license permanently. Use **Delete** for unclaimed codes. Revocation does not erase personal data or uninstall software.
- Changes apply at the next successful check. A saved active receipt can still work for up to seven days. Weekly access can run to its original deadline offline. In the local preview, leave the dashboard open and click **Check now** on the Mac to test each change immediately.
- Version 2.7.6 uses signed, time-limited online receipts. The old full-access 2.7.3 app, legacy SN1 activations and previously issued perpetual receipts running in older apps cannot be switched off by this dashboard. Never give testers the old builds.

## Customer mode after publication

Deploy the updated activation service with all ordered migrations through 0004_license_terms.sql and the inventory, delete, manage, redeem, check and presence routes before using customer mode. The dashboard stays local. After the public API is approved, deployed and verified, run `"Scripts/Super Notch Dashboard.command" --live` from the project root instead of double-clicking. The label changes to **Super Notch Pro**. Keep a separate backup of the private database and signing key. Customer mode and local preview use different databases. No preview orders will be published.

## Issue a code after launch

1. Once payment is confirmed, double-click **Scripts/Issue Super Notch Code.command** on the owner Mac with Xcode installed. Choose 1 week, 1 month or lifetime. The tool creates a fresh code and copies it after the service confirms registration. No device information is required.
2. Send the code privately to the customer. The first installation that successfully redeems it claims the purchase.
3. The customer opens **Settings → Super Notch Pro**, pastes the code and clicks **Unlock Pro** while online. The contact buttons open Telegram, Facebook and GitHub. There is no account, automatic payment processing or activation prompt at startup.

Keep the command in the project. Use `--print week`, `--print month` or `--print lifetime` to issue a code without changing the clipboard or `--check` to check the owner key without contacting the service.

## Privacy and recovery

The redemption request sends a protocol version, a code fingerprint and a random installation token. Later checks send the version, a voucher digest and the same token. The hardware UUID, Mac ID and owner’s private key stay on their respective Macs. As with any HTTPS request, the hosting provider can see network metadata such as the IP address. The Worker stores a further hash of each value, the owner’s authorization and issuance and redemption times.

The app saves the random token before redemption, so a lost response is recoverable by retrying on the same installation. Two signatures are checked offline on every launch. The local token is encrypted using a key derived from this Mac’s hardware identifier. Copying the activation files to another Mac does not normally unlock Pro.

Keep the files in `~/Library/Application Support/com.kuntisa.tisadynamicisland/` together. The original `activation-v1` file holds a legacy SN1 license. The new `activation-v1.installation` and `activation-v1.online` files hold the wrapped token and signed receipt. Removing the app alone preserves them. Erasing the files, switching macOS accounts, or changing hardware can require a replacement code. Verify the purchase before issuing a replacement. Previously activated offline-only copies still work under their original terms.

## Keys and deployment

Back up `~/Library/Application Support/Super Notch Licensing/issuer.key` in encrypted storage. Keep it outside the project and readable only by the owner. Never put it into the app, the service or a source repository. The app and service include its public verification key.

The separate `ActivationService/` project contains the Worker and database migration for the private Super Notch Activation Site. The Worker generates its own receipt signing key in D1. Preserve the database across deployments. Only the service source belongs in the private Site repository. The app uses the Site URL in `OnlineActivation.swift`. Before distributing, confirm anonymous HTTPS access to the API and run the live test. Keep the Site unpublished until public activation is approved.

## Testing

- Run `Scripts/test-dashboard.sh` with the dashboard closed. It uses a temporary owner key and database and drives the real Swift client over loopback. Set `PLAYWRIGHT_PATH` to an installed Playwright package directory to include browser UI checks. The service source must be present in `ActivationService/` alongside the Mac app project.
- `Scripts/build-activation-preview.sh` builds the owner-only preview with a separate build directory. A standard Release build keeps the hosted endpoint.

- Run `Scripts/test-activation.sh --owner` with Xcode and Node 25 to check the issuer, legacy activation and the new Swift-to-Worker flow locally using an in-memory database. It leaves the real license untouched.
- In `ActivationService/`, run `node scripts/test.mjs` for simultaneous claims, unauthorized issuance, retries and replay tests.
- After publication only, `Scripts/test-activation.sh --live` issues and consumes one real voucher. It uses temporary license files to verify retry and second-installation rejection.
- For a public release, test on a fresh Mac, including the locked previews, purchase links, redemption, and offline relaunch. Use Developer ID Application signing and notarization for distribution. Private preview builds use Apple Development signing.
