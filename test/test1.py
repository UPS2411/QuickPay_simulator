#!/usr/bin/env python3
"""QuickPay API tester. Standard library only.

    python test_quickpay.py                  # run all normal tests
    python test_quickpay.py --lockout        # also test wrong-attempt lockouts
    python test_quickpay.py --verbose        # show every request and response
    python test_quickpay.py --url <API URL> --admin-password <password>
"""
import argparse
import json
import random
import string
import sys
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor

DEFAULT_URL = "https://quickpay-api.utkarsh-2428it849.workers.dev"

parser = argparse.ArgumentParser(description="Test the QuickPay API")
parser.add_argument("--url", default=DEFAULT_URL)
parser.add_argument("--admin-password", default="1234")
parser.add_argument("--lockout", action="store_true",
                    help="test lockouts (blocks admin login from your IP for 5 minutes)")
parser.add_argument("--verbose", action="store_true")
args = parser.parse_args()
BASE = args.url.rstrip("/")

passed = 0
failed = []


def call(method, path, body=None, token=None):
    """Return (status_code, json_body)."""
    headers = {"User-Agent": "quickpay-tester", "Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    data = json.dumps(body).encode() if body is not None else None
    request = urllib.request.Request(BASE + path, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            status, raw = response.status, response.read()
    except urllib.error.HTTPError as error:
        status, raw = error.code, error.read()
    except (urllib.error.URLError, TimeoutError) as error:
        sys.exit(f"Cannot reach {BASE}: {error}")
    try:
        result = json.loads(raw) if raw else {}
    except ValueError:
        result = {"error": raw.decode(errors="replace")[:200]}
    if args.verbose:
        print(f"    {method} {path} {body or ''}\n    -> {status} {result}")
    return status, result


def check(label, actual, expected, detail=""):
    global passed
    if actual == expected:
        passed += 1
        print(f"  PASS  {label}")
    else:
        failed.append(label)
        print(f"  FAIL  {label}: got {actual!r}, expected {expected!r} {detail}")


def expect(label, status, method, path, body=None, token=None):
    """Call the API, check the status code, return the response body."""
    got, result = call(method, path, body, token)
    check(label, got, status, result.get("error", ""))
    return result


def section(title):
    print(f"\n== {title} ==")


def new_user(prefix):
    name = prefix + "_" + "".join(random.choices(string.ascii_lowercase + string.digits, k=6))
    info = {"username": name, "name": prefix.title() + " Test", "password": "testpass", "pin": "1111"}
    status, result = call("POST", "/api/auth/register", info)
    check(f"register {name}", status, 201, result.get("error", ""))
    if status != 201:
        sys.exit("Registration failed, cannot continue.")
    return {**info, "token": result["token"], "id": result["user"]["user_id"],
            "card": result["card"]["card_number"], "start": result["user"]["balance"]}


def balance(user):
    return call("GET", "/api/me", token=user["token"])[1]["user"]["balance"]


print("Testing", BASE)

section("Health")
expect("API is up", 200, "GET", "/api/health")
expect("unknown path is 404", 404, "GET", "/api/nothing")

section("Accounts")
alice = new_user("alice")
bob = new_user("bob")
expect("duplicate username rejected", 409, "POST", "/api/auth/register",
       {k: alice[k] for k in ("username", "name", "password", "pin")})
expect("bad pin rejected", 400, "POST", "/api/auth/register",
       {"username": "zz_" + alice["username"][-6:], "name": "Z", "password": "testpass", "pin": "12"})
expect("login works", 200, "POST", "/api/auth/login",
       {"username": alice["username"], "password": "testpass"})
expect("wrong password rejected", 401, "POST", "/api/auth/login",
       {"username": alice["username"], "password": "wrongpass"})
expect("profile needs a token", 401, "GET", "/api/me")
expect("update profile picture", 200, "PATCH", "/api/me", {"profile_image": 7}, alice["token"])
expect("picture 41 rejected", 400, "PATCH", "/api/me", {"profile_image": 41}, alice["token"])
expect("find user by username", 200, "GET",
       "/api/users/lookup?" + urllib.parse.urlencode({"username": bob["username"]}), token=alice["token"])

# Give both users a known balance so results do not depend on the starting amount
section("Admin setup")
status, result = call("POST", "/api/admin/login", {"password": args.admin_password})
check("admin login", status, 200, result.get("error", ""))
admin = result.get("token")
if not admin:
    sys.exit("Admin login failed. Check --admin-password, or wait 5 minutes if locked.")
for user in (alice, bob):
    expect(f"set balance of {user['username']} to 1000", 200, "PATCH",
           f"/api/admin/users/{user['id']}", {"balance": 1000}, admin)

a, b = alice["token"], bob["token"]
to_bob = {"username": bob["username"], "pin": "1111"}

section("Pay by username")
expect("pay 100", 200, "POST", "/api/pay/username", {**to_bob, "amount": 100}, a)
check("sender balance 900", balance(alice), 900)
check("receiver balance 1100", balance(bob), 1100)
result = expect("too much money gives 402", 402, "POST", "/api/pay/username", {**to_bob, "amount": 50000}, a)
check("recorded as FAILED", result.get("transaction", {}).get("status"), "FAILED")
check("balance unchanged", balance(alice), 900)
expect("negative amount rejected", 400, "POST", "/api/pay/username", {**to_bob, "amount": -10}, a)
expect("decimal amount rejected", 400, "POST", "/api/pay/username", {**to_bob, "amount": 1.5}, a)
expect("wrong pin rejected", 403, "POST", "/api/pay/username",
       {**to_bob, "pin": "9999", "amount": 1}, a)
expect("cannot pay yourself", 400, "POST", "/api/pay/username",
       {"username": alice["username"], "amount": 1, "pin": "1111"}, a)

section("QR payment")
qr = expect("get Bob's QR", 200, "GET", "/api/qr", token=b).get("payload")
expect("scan and pay 50", 200, "POST", "/api/pay/qr", {"payload": qr, "amount": 50, "pin": "1111"}, a)
check("sender balance 850", balance(alice), 850)

section("QR payment request")
request_qr = expect("Bob requests 200", 200, "POST", "/api/qr/request", {"amount": 200}, b).get("payload")
result = expect("Alice reads the request", 200, "POST", "/api/qr/decode", {"payload": request_qr}, a)
check("amount in request", result.get("amount"), 200)
expect("changed QR rejected", 400, "POST", "/api/qr/decode", {"payload": request_qr[:-6] + "AAAAAA"}, a)
pay_request = {"payload": request_qr, "pin": "1111"}
expect("pay the request", 200, "POST", "/api/pay/qr-request", pay_request, a)
expect("cannot pay it twice", 409, "POST", "/api/pay/qr-request", pay_request, a)
check("sender balance 650", balance(alice), 650)

section("Card payment")
card = {"card_number": alice["card"], "pin": "1111", "amount": 150}
expect("Bob charges Alice's card", 200, "POST", "/api/pay/card", card, b)
check("card owner balance 500", balance(alice), 500)
expect("unknown card rejected", 404, "POST", "/api/pay/card", {**card, "card_number": "9" * 16}, b)

section("Many payments at the same moment")
with ThreadPoolExecutor(max_workers=4) as pool:
    codes = list(pool.map(
        lambda _: call("POST", "/api/pay/username", {**to_bob, "amount": 200}, a)[0], range(4)))
check("only 2 of 4 succeed", codes.count(200), 2, str(codes))
check("balance never goes negative", balance(alice), 100)

section("History")
history = expect("list transactions", 200, "GET", "/api/transactions", token=a).get("transactions", [])
check("has transactions", len(history) > 0, True)
if history:
    expect("open one transaction", 200, "GET", f"/api/transactions/{history[0]['transaction_id']}", token=a)

section("Admin")
expect("normal user is blocked", 401, "GET", "/api/admin/users", token=a)
for page in ("stats", "users", f"users/{alice['id']}", "cards", "transactions"):
    expect(f"admin {page}", 200, "GET", f"/api/admin/{page}", token=admin)

if args.lockout:
    section("Lockouts")
    for _ in range(5):
        call("POST", "/api/pay/username", {**to_bob, "pin": "0000", "amount": 1}, a)
    expect("pin locked after 5 wrong tries", 429, "POST", "/api/pay/username", {**to_bob, "amount": 1}, a)
    wrong = {"username": bob["username"], "password": "wrongpass"}
    for _ in range(5):
        call("POST", "/api/auth/login", wrong)
    expect("login locked after 5 wrong tries", 429, "POST", "/api/auth/login",
           {"username": bob["username"], "password": "testpass"})
    for _ in range(5):
        call("POST", "/api/admin/login", {"password": "wrong"})
    expect("admin locked after 5 wrong tries", 429, "POST", "/api/admin/login",
           {"password": args.admin_password})

print(f"\n{passed} passed, {len(failed)} failed")
for label in failed:
    print("  -", label)
print(f"Test users left in the database: {alice['username']}, {bob['username']}")
sys.exit(1 if failed else 0)