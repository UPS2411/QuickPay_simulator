# QuickPay — Payment Interface Simulator

QuickPay is a learning project that simulates a mobile payment system: an Android app, a REST API, a SQL database and a web admin panel.

> **Simulator only.** No real money, banks or card networks are involved. Do not use real passwords, PINs or card numbers.

## Features

- Accounts with 40 selectable profile pictures
- Pay by username, QR code, one-time payment request or virtual card
- QR scanning from the camera or gallery; QR and receipt sharing
- Transaction history with search and filters
- Change name, picture, password and PIN; light and dark themes
- Web admin panel for users, cards and transactions

## Architecture

```mermaid
flowchart LR
    A[Flutter Android app] --> W[Cloudflare Worker REST API]
    P[Admin panel] --> W
    W --> D[(Cloudflare D1)]
    T[Terraform] -. deploys .-> W
    T -. creates .-> D
    G[GitHub Actions] -. builds .-> A
```

## Repository layout

```
.
├── .github/workflows/release.yml   APK build and release
├── backend/                        Terraform, worker.js, admin.tf, admin.html
├── frontend/                       Flutter app
└── test/test_quickpay.py           API tests
```

## 1. Deploy the backend

**Requirements:** [Terraform](https://developer.hashicorp.com/terraform/install) 1.5+, a Cloudflare account with a `workers.dev` subdomain, and an API token with **Workers Scripts: Edit** and **D1: Edit**.

Create `backend/terraform.tfvars` (never commit it):

```hcl
cloudflare_api_token = "your-token"
account_id           = "your-account-id"
admin_password       = "choose-a-strong-one"
```

```bash
cd backend
terraform init
terraform apply
```

Terraform prints `api_url` and `admin_url`. The database tables are created on the first API request.

| Variable | Default | Meaning |
|---|---|---|
| `project_name` | `quickpay` | Prefix for resource names |
| `admin_password` | `1234` | Admin panel password. **Change it** |
| `initial_balance` | `1000` | Starting balance for new accounts |
| `allowed_origin` | `*` | Website allowed to call the API from a browser |

`terraform destroy` removes everything, **including all data**.

## 2. Point the clients at your API

Replace the API URL in:

- `frontend/lib/config.dart` (`baseUrl`)
- `backend/admin.html` (default value of the API URL field), then run `terraform apply` again

## 3. Run the Android app

**Requirements:** current stable Flutter, and Android 7.0 or newer.

Put `1.jpeg` … `40.jpeg` and `icon.jpeg` in `frontend/assets/`.

```bash
cd frontend
flutter create . --platforms=android
flutter pub get
flutter run
```

To set the launcher icon:

```bash
dart pub global activate flutter_launcher_icons 0.14.4
dart pub global run flutter_launcher_icons
```

Permissions used: `INTERNET` and `CAMERA` (for QR scanning).

## 4. Release the APK

`.github/workflows/release.yml` builds an **arm64** APK and publishes it under **Releases** when:

| Trigger | Release name |
|---|---|
| A push that changes `frontend/` or the workflow file | `build-<number>` |
| A tag such as `v1.0.0` | `v1.0.0` |
| Manual run from the Actions tab | the version you enter |

Add `[skip ci]` to a commit message to skip a build.

**Signing (recommended).** Store your keystore as the repository secret `DEBUG_KEYSTORE_BASE64` so updates install over older versions:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$env:USERPROFILE\.android\debug.keystore")) | Set-Clipboard
```

The workflow regenerates the `android/` Gradle files on each run, keeping `AndroidManifest.xml` and the app ID. Other manual edits in `android/` are not carried over.

## 5. Test the API

Needs Python 3 only.

```bash
python test/test_quickpay.py --url https://your-api.workers.dev --admin-password your-password
```

Add `--verbose` to see requests, or `--lockout` to test rate limits (this blocks admin login from your IP for 5 minutes). Each run leaves two test users in the database.

## API reference

JSON in and out. Errors are `{"error": "..."}`. Send `Authorization: Bearer <token>` except on register, login and health.

| Method | Path | Body / query |
|---|---|---|
| GET | `/api/health` | |
| POST | `/api/auth/register` | `username, name, password, pin, profile_image?` |
| POST | `/api/auth/login` | `username, password` |
| GET / PATCH | `/api/me` | PATCH: `name?, profile_image?` |
| POST | `/api/me/password` | `current_password, new_password` |
| POST | `/api/me/pin` | `password, new_pin` |
| GET | `/api/users/lookup` | `?username=` |
| GET | `/api/qr` | |
| POST | `/api/qr/request` | `amount` |
| POST | `/api/qr/decode` | `payload` |
| POST | `/api/pay/username` | `username, amount, pin` |
| POST | `/api/pay/qr` | `payload, amount, pin` |
| POST | `/api/pay/qr-request` | `payload, pin` |
| POST | `/api/pay/card` | `card_number, amount, pin` (card owner's PIN; caller receives) |
| GET | `/api/transactions` | `?limit=&offset=` |
| GET | `/api/transactions/:id` | |
| POST | `/api/admin/login` | `password` |
| GET | `/api/admin/stats`, `/users`, `/cards`, `/transactions` | |
| GET / PATCH | `/api/admin/users/:id` | PATCH: `name, password, pin, balance, profile_image` |

| Rule | Value |
|---|---|
| Amount | whole number, 1 to 1,000,000 |
| User session | 7 days |
| Admin session | 1 hour |
| Payment request QR | 15 minutes, payable once |
| Wrong password / PIN | 5 attempts per 5 minutes |

## Database

| Table | Purpose |
|---|---|
| `users` | Account, PIN, balance, profile picture |
| `cards` | One virtual card per user |
| `transactions` | Sender, receiver, amount, method, status |
| `auth_attempts` | Limits wrong password and PIN attempts |
| `used_requests` | Stops a payment request being paid twice |

## Known limitations

- Passwords and PINs are stored as **plain text** and are visible in the admin panel.
- Changing a password does not end existing sessions.
- There is no account deletion.

## Troubleshooting

| Problem | Fix |
|---|---|
| Terraform permission error | Check the token's two permissions |
| HTTP 429 | Wait 5 minutes |
| Gradle version too low in CI | Use the workflow's "Regenerate Android files" step |
| Lint error mentioning `removeLast()` | Build with Java 21 |
