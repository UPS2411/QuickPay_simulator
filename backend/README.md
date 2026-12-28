# QuickPay backend

## Deploy
1. Put your `terraform.tfvars` in this folder (next to `main.tf`).
2. Run:

       terraform init
       terraform apply

3. Type `yes`. The `api_url` output is your API base URL. Open `<api_url>/api/health` to check it
   (a new URL can take a minute or two to start working).

The API token needs **Account > Workers Scripts > Edit** and **Account > D1 > Edit**.
Your account needs a workers.dev subdomain (open Workers & Pages in the dashboard once).

`variable.tf` here already contains your two variables, so it replaces your copy.
Keep `terraform.tfstate` safe and private: it holds secrets. `terraform destroy` deletes all data.

## API

Send JSON. Errors look like `{"error": "..."}`. Amounts are whole numbers (1 to 1000000).
After register or login, send `Authorization: Bearer <token>`.

### Accounts
| Method | Path | Body |
|---|---|---|
| POST | /api/auth/register | username, name, password, pin, profile_image (optional) |
| POST | /api/auth/login | username, password |
| GET | /api/me | |
| PATCH | /api/me | name, profile_image |
| GET | /api/users/lookup?username=bob | |

`pin` is a string of 4-6 digits. A card is created automatically at registration.

### QR codes
| Method | Path | Body |
|---|---|---|
| GET | /api/qr | returns your permanent QR text |
| POST | /api/qr/request | amount. Returns QR text, valid 15 minutes, payable once |
| POST | /api/qr/decode | payload (the scanned text) |

The API returns the QR **text**; your frontend draws the QR image from it.

### Payments
| Method | Path | Body |
|---|---|---|
| POST | /api/pay/username | username, amount, pin |
| POST | /api/pay/qr | payload, amount, pin |
| POST | /api/pay/qr-request | payload, pin |
| POST | /api/pay/card | card_number, pin, amount. Logged-in user receives; pin is the card owner's |
| GET | /api/transactions?limit=50&offset=0 | |
| GET | /api/transactions/:id | |

Success returns 200 with `transaction`. Low balance returns 402 and records a FAILED transaction.

### Admin
| Method | Path | Body |
|---|---|---|
| POST | /api/admin/login | password. Returns a token valid 1 hour |
| GET | /api/admin/stats | |
| GET | /api/admin/users | includes password, pin, balance, card number |
| GET | /api/admin/users/:id | user and their transactions |
| PATCH | /api/admin/users/:id | name, password, pin, balance, profile_image |
| GET | /api/admin/cards | |
| GET | /api/admin/transactions | |

Lists accept `limit` and `offset`.

### Limits
5 attempts per 5 minutes for login, PIN and admin password (then HTTP 429).
An admin update to a user lifts that user's lockout.

## Example

    const API = "https://quickpay-api.YOURNAME.workers.dev";
    const res = await fetch(API + "/api/auth/login", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ username: "alice", password: "secret" })
    });
    const { token } = await res.json();
