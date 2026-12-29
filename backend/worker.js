// QuickPay API: Cloudflare Worker + D1. All money values are whole integers.

const SCHEMA = [
  `CREATE TABLE IF NOT EXISTS users (
    user_id INTEGER PRIMARY KEY AUTOINCREMENT,
    username TEXT UNIQUE NOT NULL,
    name TEXT NOT NULL,
    password TEXT NOT NULL,
    pin TEXT NOT NULL,
    balance INTEGER NOT NULL DEFAULT 0,
    profile_image INTEGER DEFAULT 1 CHECK(profile_image BETWEEN 1 AND 40),
    created_at TEXT DEFAULT CURRENT_TIMESTAMP
  )`,
  `CREATE TABLE IF NOT EXISTS cards (
    card_id INTEGER PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER UNIQUE NOT NULL,
    card_number TEXT UNIQUE NOT NULL,
    created_at TEXT DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(user_id)
  )`,
  `CREATE TABLE IF NOT EXISTS transactions (
    transaction_id INTEGER PRIMARY KEY AUTOINCREMENT,
    sender_id INTEGER NOT NULL,
    receiver_id INTEGER NOT NULL,
    amount INTEGER NOT NULL CHECK(amount > 0),
    payment_method TEXT NOT NULL CHECK(payment_method IN ('USERNAME','QR','QR_REQUEST','CARD')),
    status TEXT NOT NULL DEFAULT 'SUCCESS' CHECK(status IN ('SUCCESS','FAILED')),
    created_at TEXT DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (sender_id) REFERENCES users(user_id),
    FOREIGN KEY (receiver_id) REFERENCES users(user_id)
  )`,
  `CREATE INDEX IF NOT EXISTS idx_transactions_sender ON transactions(sender_id)`,
  `CREATE INDEX IF NOT EXISTS idx_transactions_receiver ON transactions(receiver_id)`,
  // Helper tables (not part of the core design)
  `CREATE TABLE IF NOT EXISTS auth_attempts (key TEXT PRIMARY KEY, fails INTEGER NOT NULL, window_start INTEGER NOT NULL)`,
  `CREATE TABLE IF NOT EXISTS used_requests (nonce TEXT PRIMARY KEY)`,
];

const MAX_AMOUNT = 1000000;
const USER_TOKEN_SECONDS = 7 * 86400;
const ADMIN_TOKEN_SECONDS = 3600;
const QR_REQUEST_SECONDS = 900;
const LOCK_SECONDS = 300;
const MAX_ATTEMPTS = 5;

let schemaReady = false;

class ApiError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}
const fail = (status, message) => { throw new ApiError(status, message); };
const now = () => Math.floor(Date.now() / 1000);

/* ---------- signed tokens (HMAC-SHA256) ---------- */

const enc = new TextEncoder();
const b64url = (bytes) =>
  btoa(String.fromCharCode(...new Uint8Array(bytes))).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
const unb64url = (s) =>
  Uint8Array.from(atob(s.replace(/-/g, "+").replace(/_/g, "/")), (c) => c.charCodeAt(0));
const hmacKey = (secret) =>
  crypto.subtle.importKey("raw", enc.encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign", "verify"]);

async function sign(env, data, ttl) {
  const body = b64url(enc.encode(JSON.stringify({ ...data, exp: now() + ttl })));
  const sig = await crypto.subtle.sign("HMAC", await hmacKey(env.TOKEN_SECRET), enc.encode(body));
  return `${body}.${b64url(sig)}`;
}

async function verify(env, token, type) {
  try {
    const [body, sig] = String(token).split(".");
    const ok = await crypto.subtle.verify("HMAC", await hmacKey(env.TOKEN_SECRET), unb64url(sig), enc.encode(body));
    if (!ok) return null;
    const data = JSON.parse(new TextDecoder().decode(unb64url(body)));
    return data.typ === type && data.exp > now() ? data : null;
  } catch {
    return null;
  }
}

/* ---------- validation ---------- */

function str(value, field, min, max) {
  if (typeof value !== "string" || value.length < min || value.length > max)
    fail(400, `${field} must be ${min}-${max} characters`);
  return value;
}
function username(value) {
  const u = String(value ?? "").trim().toLowerCase();
  if (!/^[a-z0-9_.]{3,20}$/.test(u)) fail(400, "username must be 3-20 characters: a-z, 0-9, _ or .");
  return u;
}
function pin(value) {
  if (typeof value !== "string" || !/^\d{4,6}$/.test(value)) fail(400, "pin must be a string of 4-6 digits");
  return value;
}
function amount(value) {
  if (!Number.isInteger(value) || value < 1 || value > MAX_AMOUNT)
    fail(400, `amount must be a whole number from 1 to ${MAX_AMOUNT}`);
  return value;
}
function avatar(value) {
  if (!Number.isInteger(value) || value < 1 || value > 40) fail(400, "profile_image must be 1-40");
  return value;
}

/* ---------- brute-force protection ---------- */

// Counts the attempt before checking the secret, so parallel guesses cannot slip through.
async function countAttempt(env, key) {
  const t = now();
  const row = await env.DB.prepare(
    `INSERT INTO auth_attempts (key, fails, window_start) VALUES (?1, 1, ?2)
     ON CONFLICT(key) DO UPDATE SET
       fails = CASE WHEN window_start <= ?3 THEN 1 ELSE fails + 1 END,
       window_start = CASE WHEN window_start <= ?3 THEN ?2 ELSE window_start END
     RETURNING fails`
  ).bind(key, t, t - LOCK_SECONDS).first();
  if (row.fails > MAX_ATTEMPTS) fail(429, "too many attempts, try again in a few minutes");
}
const clearAttempts = (env, key) => env.DB.prepare("DELETE FROM auth_attempts WHERE key = ?").bind(key).run();

async function checkPin(env, user, value) {
  const key = `pin:${user.user_id}`;
  await countAttempt(env, key);
  if (pin(value) !== user.pin) fail(403, "incorrect pin");
  await clearAttempts(env, key);
}

/* ---------- users ---------- */

const userById = (env, id) => env.DB.prepare("SELECT * FROM users WHERE user_id = ?").bind(id).first();
const userByName = (env, name) => env.DB.prepare("SELECT * FROM users WHERE username = ?").bind(username(name)).first();
const cardOf = (env, id) =>
  env.DB.prepare("SELECT card_id, card_number, created_at FROM cards WHERE user_id = ?").bind(id).first();

const publicUser = (u) => ({ user_id: u.user_id, username: u.username, name: u.name, profile_image: u.profile_image });
const selfUser = (u) => ({ ...publicUser(u), balance: u.balance, created_at: u.created_at });

function newCardNumber() {
  // 9999 is not a real card network prefix
  const digits = crypto.getRandomValues(new Uint8Array(12));
  return "9999" + Array.from(digits, (d) => d % 10).join("");
}

/* ---------- payments ---------- */

const TX_SELECT = `SELECT t.*, s.username AS sender_username, s.name AS sender_name, s.profile_image AS sender_image,
    r.username AS receiver_username, r.name AS receiver_name, r.profile_image AS receiver_image
  FROM transactions t
  JOIN users s ON s.user_id = t.sender_id
  JOIN users r ON r.user_id = t.receiver_id`;

// D1 runs a batch as one transaction, so the balance check and both updates are atomic.
async function transfer(env, sender, receiver, value, method, nonce) {
  if (sender.user_id === receiver.user_id) fail(400, "you cannot pay yourself");
  const statements = [];
  if (nonce) statements.push(env.DB.prepare("INSERT INTO used_requests (nonce) VALUES (?)").bind(nonce));
  const insertAt = statements.length;
  statements.push(
    env.DB.prepare(
      `INSERT INTO transactions (sender_id, receiver_id, amount, payment_method, status)
       SELECT ?1, ?2, ?3, ?4, CASE WHEN balance >= ?3 THEN 'SUCCESS' ELSE 'FAILED' END
       FROM users WHERE user_id = ?1
       RETURNING *`
    ).bind(sender.user_id, receiver.user_id, value, method),
    env.DB.prepare(
      `UPDATE users SET balance = balance + CASE WHEN user_id = ?1 THEN -?3 ELSE ?3 END
       WHERE user_id IN (?1, ?2)
         AND (SELECT status FROM transactions WHERE transaction_id = last_insert_rowid()) = 'SUCCESS'`
    ).bind(sender.user_id, receiver.user_id, value)
  );
  // A failed payment must not use up the payment request
  if (nonce)
    statements.push(
      env.DB.prepare(
        `DELETE FROM used_requests WHERE nonce = ?
           AND (SELECT status FROM transactions WHERE transaction_id = last_insert_rowid()) = 'FAILED'`
      ).bind(nonce)
    );

  let results;
  try {
    results = await env.DB.batch(statements);
  } catch (e) {
    if (nonce && String(e.message).includes("used_requests")) fail(409, "this payment request was already paid");
    throw e;
  }
  return results[insertAt].results[0];
}

const paymentReply = (tx) =>
  tx.status === "SUCCESS"
    ? { body: { transaction: tx } }
    : { status: 402, body: { error: "insufficient balance", transaction: tx } };

async function readQr(env, payload) {
  const text = str(payload, "payload", 1, 1000);
  if (text.startsWith("quickpay://pay?u=")) {
    const receiver = await userByName(env, text.slice("quickpay://pay?u=".length));
    if (!receiver) fail(404, "user not found");
    return { method: "QR", receiver };
  }
  if (text.startsWith("quickpay://request?t=")) {
    const data = await verify(env, text.slice("quickpay://request?t=".length), "qr");
    if (!data) fail(400, "invalid or expired payment request");
    const receiver = await userById(env, data.sub);
    if (!receiver) fail(404, "user not found");
    return { method: "QR_REQUEST", receiver, amount: data.amount, nonce: data.nonce, expires_at: data.exp };
  }
  fail(400, "not a QuickPay QR code");
}

/* ---------- routes ---------- */

const routes = [];
const route = (method, path, access, handler) =>
  routes.push({ method, path, access, handler, regex: new RegExp(`^${path.replace(/:id/g, "(\\d+)")}$`) });

route("GET", "/api/health", "public", async () => ({ body: { ok: true } }));

route("POST", "/api/auth/register", "public", async ({ env, body }) => {
  const u = username(body.username);
  const name = str(String(body.name ?? "").trim(), "name", 1, 50);
  const password = str(body.password, "password", 4, 64);
  const userPin = pin(body.pin);
  const image = body.profile_image === undefined ? 1 : avatar(body.profile_image);
  try {
    await env.DB.batch([
      env.DB.prepare(
        "INSERT INTO users (username, name, password, pin, balance, profile_image) VALUES (?, ?, ?, ?, ?, ?)"
      ).bind(u, name, password, userPin, Number(env.INITIAL_BALANCE), image),
      env.DB.prepare("INSERT INTO cards (user_id, card_number) SELECT user_id, ? FROM users WHERE username = ?")
        .bind(newCardNumber(), u),
    ]);
  } catch (e) {
    if (String(e.message).includes("users.username")) fail(409, "username already taken");
    throw e;
  }
  const user = await userByName(env, u);
  const token = await sign(env, { typ: "auth", sub: user.user_id }, USER_TOKEN_SECONDS);
  return { status: 201, body: { token, user: selfUser(user), card: await cardOf(env, user.user_id) } };
});

route("POST", "/api/auth/login", "public", async ({ env, body }) => {
  const u = username(body.username);
  const password = str(body.password, "password", 1, 64);
  await countAttempt(env, `login:${u}`);
  const user = await userByName(env, u);
  if (!user || user.password !== password) fail(401, "incorrect username or password");
  await clearAttempts(env, `login:${u}`);
  const token = await sign(env, { typ: "auth", sub: user.user_id }, USER_TOKEN_SECONDS);
  return { body: { token, user: selfUser(user) } };
});

route("GET", "/api/me", "user", async ({ env, user }) => ({
  body: { user: selfUser(user), card: await cardOf(env, user.user_id) },
}));

route("PATCH", "/api/me", "user", async ({ env, user, body }) => {
  const name = body.name === undefined ? user.name : str(String(body.name).trim(), "name", 1, 50);
  const image = body.profile_image === undefined ? user.profile_image : avatar(body.profile_image);
  await env.DB.prepare("UPDATE users SET name = ?, profile_image = ? WHERE user_id = ?")
    .bind(name, image, user.user_id).run();
  return { body: { user: selfUser(await userById(env, user.user_id)) } };
});

// Both need the current password, and share the login attempt limit
async function checkPassword(env, user, value) {
  const key = `login:${user.username}`;
  await countAttempt(env, key);
  if (value !== user.password) fail(403, "incorrect password");
  await clearAttempts(env, key);
}

route("POST", "/api/me/password", "user", async ({ env, user, body }) => {
  const next = str(body.new_password, "new_password", 4, 64);
  await checkPassword(env, user, body.current_password);
  await env.DB.prepare("UPDATE users SET password = ? WHERE user_id = ?").bind(next, user.user_id).run();
  return { body: { ok: true } };
});

route("POST", "/api/me/pin", "user", async ({ env, user, body }) => {
  const next = pin(body.new_pin);
  await checkPassword(env, user, body.password);
  await env.DB.prepare("UPDATE users SET pin = ? WHERE user_id = ?").bind(next, user.user_id).run();
  await clearAttempts(env, `pin:${user.user_id}`);
  return { body: { ok: true } };
});

route("GET", "/api/users/lookup", "user", async ({ env, url }) => {
  const found = await userByName(env, url.searchParams.get("username"));
  if (!found) fail(404, "user not found");
  return { body: { user: publicUser(found) } };
});

route("GET", "/api/qr", "user", async ({ user }) => ({ body: { payload: `quickpay://pay?u=${user.username}` } }));

route("POST", "/api/qr/request", "user", async ({ env, user, body }) => {
  const value = amount(body.amount);
  const token = await sign(env, { typ: "qr", sub: user.user_id, amount: value, nonce: crypto.randomUUID() }, QR_REQUEST_SECONDS);
  return { body: { payload: `quickpay://request?t=${token}`, amount: value, expires_in: QR_REQUEST_SECONDS } };
});

route("POST", "/api/qr/decode", "user", async ({ env, body }) => {
  const qr = await readQr(env, body.payload);
  return {
    body: { payment_method: qr.method, receiver: publicUser(qr.receiver), amount: qr.amount ?? null, expires_at: qr.expires_at ?? null },
  };
});

route("POST", "/api/pay/username", "user", async ({ env, user, body }) => {
  const value = amount(body.amount);
  const receiver = await userByName(env, body.username);
  if (!receiver) fail(404, "user not found");
  await checkPin(env, user, body.pin);
  return paymentReply(await transfer(env, user, receiver, value, "USERNAME"));
});

route("POST", "/api/pay/qr", "user", async ({ env, user, body }) => {
  const qr = await readQr(env, body.payload);
  if (qr.method !== "QR") fail(400, "use /api/pay/qr-request for this code");
  const value = amount(body.amount);
  await checkPin(env, user, body.pin);
  return paymentReply(await transfer(env, user, qr.receiver, value, "QR"));
});

route("POST", "/api/pay/qr-request", "user", async ({ env, user, body }) => {
  const qr = await readQr(env, body.payload);
  if (qr.method !== "QR_REQUEST") fail(400, "use /api/pay/qr for this code");
  await checkPin(env, user, body.pin);
  return paymentReply(await transfer(env, user, qr.receiver, qr.amount, "QR_REQUEST", qr.nonce));
});

// Point-of-sale style: the logged-in user is the merchant, the card owner enters their pin.
route("POST", "/api/pay/card", "user", async ({ env, user, body }) => {
  const number = String(body.card_number ?? "").replace(/\s/g, "");
  if (!/^\d{16}$/.test(number)) fail(400, "card_number must be 16 digits");
  const value = amount(body.amount);
  const owner = await env.DB.prepare(
    "SELECT u.* FROM users u JOIN cards c ON c.user_id = u.user_id WHERE c.card_number = ?"
  ).bind(number).first();
  if (!owner) fail(404, "card not found");
  await checkPin(env, owner, body.pin);
  const tx = await transfer(env, owner, user, value, "CARD");
  return paymentReply(tx);
});

function page(url) {
  const limit = Math.min(Math.max(parseInt(url.searchParams.get("limit")) || 50, 1), 200);
  const offset = Math.max(parseInt(url.searchParams.get("offset")) || 0, 0);
  return { limit, offset };
}

route("GET", "/api/transactions", "user", async ({ env, user, url }) => {
  const { limit, offset } = page(url);
  const { results } = await env.DB.prepare(
    `${TX_SELECT} WHERE t.sender_id = ?1 OR (t.receiver_id = ?1 AND t.status = 'SUCCESS')
     ORDER BY t.transaction_id DESC LIMIT ?2 OFFSET ?3`
  ).bind(user.user_id, limit, offset).all();
  return {
    body: { transactions: results.map((t) => ({ ...t, direction: t.sender_id === user.user_id ? "SENT" : "RECEIVED" })) },
  };
});

route("GET", "/api/transactions/:id", "user", async ({ env, user, params }) => {
  const tx = await env.DB.prepare(`${TX_SELECT} WHERE t.transaction_id = ?1 AND (t.sender_id = ?2 OR t.receiver_id = ?2)`)
    .bind(params[0], user.user_id).first();
  if (!tx) fail(404, "transaction not found");
  return { body: { transaction: tx } };
});

/* ---------- admin ---------- */

route("POST", "/api/admin/login", "public", async ({ env, body, request }) => {
  const key = `admin:${request.headers.get("CF-Connecting-IP") || "local"}`;
  await countAttempt(env, key);
  if (body.password !== env.ADMIN_PASSWORD) fail(401, "incorrect admin password");
  await clearAttempts(env, key);
  return { body: { token: await sign(env, { typ: "admin" }, ADMIN_TOKEN_SECONDS), expires_in: ADMIN_TOKEN_SECONDS } };
});

route("GET", "/api/admin/stats", "admin", async ({ env }) => ({
  body: await env.DB.prepare(
    `SELECT (SELECT COUNT(*) FROM users) AS users,
            (SELECT COUNT(*) FROM cards) AS cards,
            (SELECT COALESCE(SUM(balance), 0) FROM users) AS total_balance,
            (SELECT COUNT(*) FROM transactions WHERE status = 'SUCCESS') AS successful_transactions,
            (SELECT COUNT(*) FROM transactions WHERE status = 'FAILED') AS failed_transactions,
            (SELECT COALESCE(SUM(amount), 0) FROM transactions WHERE status = 'SUCCESS') AS total_volume`
  ).first(),
}));

const ADMIN_USERS = `SELECT u.*, c.card_number FROM users u LEFT JOIN cards c ON c.user_id = u.user_id`;

route("GET", "/api/admin/users", "admin", async ({ env, url }) => {
  const { limit, offset } = page(url);
  const { results } = await env.DB.prepare(`${ADMIN_USERS} ORDER BY u.user_id DESC LIMIT ? OFFSET ?`).bind(limit, offset).all();
  return { body: { users: results } };
});

route("GET", "/api/admin/users/:id", "admin", async ({ env, params }) => {
  const user = await env.DB.prepare(`${ADMIN_USERS} WHERE u.user_id = ?`).bind(params[0]).first();
  if (!user) fail(404, "user not found");
  const { results } = await env.DB.prepare(
    `${TX_SELECT} WHERE t.sender_id = ?1 OR t.receiver_id = ?1 ORDER BY t.transaction_id DESC LIMIT 200`
  ).bind(params[0]).all();
  return { body: { user, transactions: results } };
});

route("PATCH", "/api/admin/users/:id", "admin", async ({ env, params, body }) => {
  const user = await userById(env, params[0]);
  if (!user) fail(404, "user not found");
  const sets = [];
  const values = [];
  const set = (column, value) => { sets.push(`${column} = ?`); values.push(value); };
  if (body.name !== undefined) set("name", str(String(body.name).trim(), "name", 1, 50));
  if (body.password !== undefined) set("password", str(body.password, "password", 4, 64));
  if (body.pin !== undefined) set("pin", pin(body.pin));
  if (body.profile_image !== undefined) set("profile_image", avatar(body.profile_image));
  if (body.balance !== undefined) {
    if (!Number.isSafeInteger(body.balance) || body.balance < 0) fail(400, "balance must be a whole number, 0 or more");
    set("balance", body.balance);
  }
  if (!sets.length) fail(400, "nothing to update");
  await env.DB.prepare(`UPDATE users SET ${sets.join(", ")} WHERE user_id = ?`).bind(...values, params[0]).run();
  // Also lifts any lockout on this account
  await clearAttempts(env, `login:${user.username}`);
  await clearAttempts(env, `pin:${user.user_id}`);
  return { body: { user: await env.DB.prepare(`${ADMIN_USERS} WHERE u.user_id = ?`).bind(params[0]).first() } };
});

route("GET", "/api/admin/cards", "admin", async ({ env, url }) => {
  const { limit, offset } = page(url);
  const { results } = await env.DB.prepare(
    `SELECT c.*, u.username, u.name FROM cards c JOIN users u ON u.user_id = c.user_id
     ORDER BY c.card_id DESC LIMIT ? OFFSET ?`
  ).bind(limit, offset).all();
  return { body: { cards: results } };
});

route("GET", "/api/admin/transactions", "admin", async ({ env, url }) => {
  const { limit, offset } = page(url);
  const { results } = await env.DB.prepare(`${TX_SELECT} ORDER BY t.transaction_id DESC LIMIT ? OFFSET ?`)
    .bind(limit, offset).all();
  return { body: { transactions: results } };
});

/* ---------- entry point ---------- */

async function handle(request, env, url) {
  if (url.pathname === "/" || url.pathname === "/api") {
    return { body: { name: "QuickPay API", endpoints: routes.map((r) => `${r.method} ${r.path}`) } };
  }
  const matches = routes.filter((r) => r.regex.test(url.pathname));
  if (!matches.length) fail(404, "not found");
  const matched = matches.find((r) => r.method === request.method);
  if (!matched) fail(405, "method not allowed");

  let body = {};
  if (request.method === "POST" || request.method === "PATCH") {
    body = await request.json().catch(() => null);
    if (!body || typeof body !== "object" || Array.isArray(body)) fail(400, "request body must be a JSON object");
  }

  if (!schemaReady) {
    await env.DB.batch(SCHEMA.map((s) => env.DB.prepare(s)));
    schemaReady = true;
  }

  const context = { request, env, url, body, params: url.pathname.match(matched.regex).slice(1).map(Number) };
  if (matched.access !== "public") {
    const token = (request.headers.get("Authorization") || "").replace(/^Bearer /, "");
    const data = await verify(env, token, matched.access === "admin" ? "admin" : "auth");
    if (!data) fail(401, "missing or expired token");
    if (matched.access === "user") {
      context.user = await userById(env, data.sub);
      if (!context.user) fail(401, "account no longer exists");
    }
  }
  return matched.handler(context);
}

export default {
  async fetch(request, env) {
    const headers = {
      "Access-Control-Allow-Origin": env.ALLOWED_ORIGIN || "*",
      "Access-Control-Allow-Methods": "GET, POST, PATCH, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type, Authorization",
      "Access-Control-Max-Age": "86400",
      "Cache-Control": "no-store",
    };
    if (request.method === "OPTIONS") return new Response(null, { status: 204, headers });
    try {
      const { status = 200, body } = await handle(request, env, new URL(request.url));
      return Response.json(body, { status, headers });
    } catch (e) {
      if (!(e instanceof ApiError)) console.error(e.stack || e);
      return Response.json(
        { error: e instanceof ApiError ? e.message : "server error" },
        { status: e.status || 500, headers }
      );
    }
  },
};
