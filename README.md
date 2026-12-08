# Cheerie

Chit funds with live draws, Aadhaar-verified members and WhatsApp reminders.
**One Flutter codebase** for Android, iOS and the web, with two roles in the same app:

| Member | Organiser |
|---|---|
| Phone + PIN login | Email + password, public sign-up with a private workspace |
| Aadhaar Secure QR verification (photo fallback) | Several chits per workspace, several organisers |
| Next draw countdown, payouts | Members: add, edit, import a list, send logins on WhatsApp |
| Live draw — same moment on every phone, live organiser audio | Aadhaar review: verify / reject, view photos |
| Payments by UPI, payment history | Monthly payment tracking |
| Results and **replay** with the recorded audio | Live draw console: open room, mic, draw winners, publish |
| Switch between chits | Reminders: draw announcement, dues, Aadhaar |

## Run it

Needs Flutter 3.27 or newer.

```bash
git clone https://github.com/SheikhSajad/cheerie.git
cd cheerie
./tool/setup.sh            # creates android/ios/web folders, permissions, icons, runs analyze
flutter run -d chrome      # web
flutter run                # phone or simulator
```

`tool/setup.sh` is safe to re-run. It:

- generates the platform folders (`com.sbnapps.cheerie`)
- adds Android `CAMERA`, `RECORD_AUDIO`, `MODIFY_AUDIO_SETTINGS` and `INTERNET` permissions, with minSdk 23
- adds the iOS camera, microphone and photo usage text, and sets iOS 13
- generates the Cheerie icons from `assets/icon/`

The platform folders are git-ignored until you customise native code. Remove the lines from `.gitignore` when you do.

## Build and release

```bash
flutter build web --release        # static site → build/web (host on GitHub Pages / any CDN)
flutter build appbundle            # Play Store
flutter build ipa                  # App Store (open ios/ in Xcode for signing)
```

For the web build on a sub-path, add `--base-href /path/`. Live audio needs HTTPS (browsers block the mic otherwise).

## Code map

```
lib/
  main.dart                 Supabase init, MaterialApp
  app/root.dart             picks Welcome / Member / Organiser by session
  app/theme.dart            Cheerie colours (violet #4A2FD0, sun #FFB020)
  core/                     config, API wrapper, error texts, session, plan maths, WhatsApp texts
  live/channel.dart         Supabase Realtime room: poke / sig / presence
  live/audio.dart           WebRTC organiser → members (Broadcaster / Listener)
  live/recorder.dart        records the organiser for the replay
  widgets/                  shared UI, the draw drum, replay player
  features/auth/            welcome (role picker), member login, organiser login / sign-up
  features/member/          controller, KYC, home, live, payments, results, profile
  features/org/             controller, chit switcher, home, members, payments, live console, reminders, settings
```

State: Riverpod `ChangeNotifierProvider`s (`sessionProvider`, `memberProvider`, `orgProvider`).

## Backend (Supabase)

Project `ryolwbifazhxyzmkuala`, private schema `chit`. The app never touches tables directly: every call is a
`SECURITY DEFINER` function that checks a session token. The anon key in `core/config.dart` is public by design.

**Auth** — `chit_member_login(p_phone, p_pin)`, `chit_org_login(p_login, p_password)`,
`chit_org_signup(p_name, p_org, p_login, p_password)`, `chit_logout(p_token)` → `{token}`

**Member** — `chit_member_state(p_token, p_chit?)` → chit, draws, live, pool, me, paid, my_chits, server_now

**Organiser** (all take `p_token`)

| Function | Extra params |
|---|---|
| `chit_org_chits` | — |
| `chit_org_create_chit` | `p` (plan json) → id |
| `chit_org_save_plan` / `chit_org_delete_chit` | `p_chit`, `p` / `p_chit` |
| `chit_org_state` | `p_chit` |
| `chit_org_save_member` | `p_chit, p_id?, p_name, p_phone, p_pin?` |
| `chit_org_remove_member` / `chit_org_import` | `p_chit, p_id` / `p_chit, p_rows` |
| `chit_org_toggle_pay` | `p_chit, p_member, p_month` |
| `chit_org_set_kyc` | `p_id, p_status` (`verified` / `missing`) |
| `chit_org_live_open / spin / audio / cancel / finish` | `p_chit` (+ `p_audio` / `p_on` / `p_timeline`) |
| `chit_org_rename_team`, `chit_org_change_password` | `p_name` / `p_old, p_new` |
| `chit_org_list_organisers / add / remove / reset` | owner only |

**Edge function `chit`** (`POST {action, ...}`): `kyc_qr` (verifies UIDAI's RSA signature server-side),
`kyc_photos`, `kyc_photo_urls`, `upload_audio`.

**Realtime** — channel `chit-live-<live_channel>`. Broadcast `poke` = "state changed, refetch"; `sig` = WebRTC
signalling (`hello`, `offer`, `answer`, `ice`, `ice-m`, `org-on`, `org-off`). Presence `{who: member|organiser}`.
Winners are picked by the server; every device animates against server time, so all screens reveal together.
The protocol matches the existing web apps, so Flutter and browser clients can join the same draw.

## Later

Push notifications, WhatsApp OTP login, a TURN server for live audio on strict mobile networks.
