<img width="1670" height="942" alt="Architecture" src="https://github.com/user-attachments/assets/456758e8-9b69-42c1-98eb-36d181b22953" />

# Mangeoire Intelligente

Smart cattle feeder: each cow is identified by RFID, its consumption is measured by a load cell, an AI module detects appetite anomalies and the farmer / admin are alerted in two Flutter apps.

```
ESP32 (RFID + load cell + servo)
   │  CoAP over DTLS-PSK (Wi-Fi)
   ▼
Raspberry Pi 4: CoAPS proxy + Node-RED + RabbitMQ + 2 AI services (FastAPI)
   │  AMQP (Tailscale private network)
   ▼
Cloud server (FastAPI on Render)  ──►  MongoDB Atlas (db "farm")
   │  REST + WebSocket (WSS)
   ▼
Flutter apps: mangeoire_admin (super admin + admin) · mangeoire_eleveur (farmer)
```

## Repository layout

| Folder | Content |
|---|---|
| `MI_server/` | FastAPI backend (REST, WebSocket, alerts, auth, MongoDB) |
| `mangeoire_admin/` | Flutter app for the **super admin** and the **admin** (EN / FR / AR) |
| `mangeoire_eleveur/` | Flutter app for the **farmer** (FR / AR / EN) |
| `raspberry/` | Node-RED flows, AI services, proxy *(adapt to your folder names)* |
| `esp32/` | Firmware *(adapt to your folder name)* |

Branch used for deployment: `final`.

## Prerequisites

- Flutter SDK (stable) and Android Studio or a physical Android phone
- Python 3.11+ (only to run the server locally)
- A MongoDB Atlas cluster (database `farm`)
- Internet access (the server is hosted on Render's free tier)

## 1. Run the server

### Option A: use the hosted server (simplest)

The apps already point to **https://mangeoire-server.onrender.com**.

- Open `https://mangeoire-server.onrender.com/docs` to check that it is up.
- The free tier goes to sleep: the first request after a pause can take about 50 seconds. Open `/docs` once before a demo to wake it up.

### Option B: run it locally

```bash
cd MI_server
python -m venv .venv
# Windows: .venv\Scripts\activate      Linux/macOS: source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env        # then fill the values (see below)
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Environment variables (names to confirm against `MI_server/app/config`):

| Variable | Meaning |
|---|---|
| `MONGO_URI` | MongoDB Atlas connection string |
| `JWT_SECRET` | Secret used to sign tokens |
| `AMQP_URL` | RabbitMQ URL (only if you want the Raspberry Pi data flow) |
| SMTP settings | Gmail account used for confirmation e-mails |

Never commit `.env`. If a password was ever pushed to GitHub, change it.

### Deploy on Render

1. New Web Service connected to the GitHub repo.
2. **Branch:** `final`
3. **Root Directory:** `MI_server`
4. **Auto-Deploy:** On Commit
5. Add the same environment variables in Render → Environment.
6. After every push, check Render → Events for a successful deploy, then check `/docs`.

## 2. Run the Flutter apps

Same steps for both apps (`mangeoire_admin` and `mangeoire_eleveur`):

```bash
cd mangeoire_admin          # or mangeoire_eleveur
flutter pub get
flutter run --dart-define=API_BASE_URL=https://mangeoire-server.onrender.com
```

- The default server URL is in `lib/core/config.dart`. Do not leave an old `--dart-define` pointing to another server, or login will fail.
- Local server from the Android emulator: `--dart-define=API_BASE_URL=http://10.0.2.2:8000`.
- Local server from a real phone: use your PC's IP on the same Wi-Fi, for example `http://192.168.1.20:8000`.
- Build an installable APK: `flutter build apk --release` (output in `build/app/outputs/flutter-apk/`).

If the apps do not compile after copying files, check that `pubspec.yaml` lists the assets and fonts, with the same indentation as the other entries:

```yaml
flutter:
  assets:
    - assets/icons/
    - assets/branding/
    - assets/anim/
  fonts:
    - family: Poppins
      fonts:
        - asset: assets/fonts/Poppins-Regular.ttf
        - asset: assets/fonts/Poppins-Medium.ttf
          weight: 500
        - asset: assets/fonts/Poppins-SemiBold.ttf
          weight: 600
        - asset: assets/fonts/Poppins-Bold.ttf
          weight: 700
        - asset: assets/fonts/Poppins-ExtraBold.ttf
          weight: 800
```

## 3. First use (who creates what)

1. **Super admin** logs in to `mangeoire_admin`.
2. A future **admin** creates an account request; the super admin approves it (account becomes *approved*) and a confirmation e-mail is sent.
3. The **admin** logs in, adds cows and feeders, and invites a farmer with a code or a QR.
4. The **farmer** installs `mangeoire_eleveur`, creates the account from the invitation (code or QR) and later logs back in by scanning the login QR.
5. The admin sends alerts / tasks (sell, weigh, butcher, vet). The farmer opens the cow, picks the action, presses **Confirm** (animation), then taps the **done** square on the alert. The admin receives "done by [farmer name]".
6. Subscriptions: the admin requests a renewal, the super admin approves it for 1, 3, 6 or 12 months.

Language (English, Français, العربية with right-to-left layout), dark mode and fingerprint lock are in the **Profile / Settings** screen.

## 4. Raspberry Pi and ESP32 (hardware side)

**Raspberry Pi 4**

1. Start RabbitMQ, the CoAPS proxy, Node-RED and the two AI services (ration estimation with LightGBM, appetite classification with Random Forest).
2. Import the Node-RED flow and set the RabbitMQ and server credentials.
3. Join the Tailscale network so the Pi can reach the cloud server without opening a router port.
4. Open the local Node-RED page to check that measures arrive.

**ESP32**

1. Wire RFID MFRC522 (SPI), load cell with HX711, SG90 servo (separate 5 V supply).
2. In the firmware, set the Wi-Fi name and password, the Pi's IP address and the DTLS pre-shared key.
3. Flash with Arduino IDE or PlatformIO, then open the serial monitor to check the RFID reads and the CoAP replies.

Data flow: ESP32 → CoAP/DTLS → Node-RED → RabbitMQ (AMQP) → FastAPI → MongoDB → apps (REST + WebSocket). An alert is raised after **3 consecutive days** of abnormal appetite.

## 5. Troubleshooting

| Problem | Cause and fix |
|---|---|
| Login does not work | Wrong server URL. Check `lib/core/config.dart` and remove any old `--dart-define=API_BASE_URL`. Open `/docs` to wake Render. |
| First request is very slow | Render free tier was asleep. Wait about 50 seconds and retry. |
| "Une erreur est survenue" when tapping the done square | The deployed server does not have `POST /alerts/{id}/done`. Check `/docs`; if the route is missing, redeploy on Render (branch `final`, Root Directory `MI_server`, Manual Deploy). |
| New server route missing after push | Render did not redeploy: check branch, Root Directory and Auto-Deploy, then Manual Deploy. |
| Raw key such as `nav_stats` shown in the UI | Missing translation key in `sa_strings.dart` or the language files. |
| No notification with the app closed | Allow notifications and disable battery optimisation for the app on the phone. |
| Cow search by NFC does not work | NFC must be enabled on the phone and the tag must hold the cow's tag ID. |

## 6. Team

ISET Bizerte, December 2026: Aziz Amdouni, Oubay Khedhiri, Oussema Fkaier, Mondher Belkhouja.

