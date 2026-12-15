# DealDosti app: login sessions API

Base URL: `https://dealdosti.co.in/panel`

## Rules

- **Web:** 1 login per account at a time. It ends after 2 hours without activity.
- **App:** up to **2 devices** per account at the same time. An app login never expires. It ends only when:
  - the user logs out,
  - the user is logged out from another device,
  - the password changes, or
  - the account is deactivated.
- **The app is for customers only.** Seller and staff accounts are refused with **403** (`appNotAllowed: true` or the supplier-account message). Show the `message` and keep the user on the login screen.
- A 3rd device login is refused with **409**. The response lists the logged-in devices and gives a `logout_token`. The app uses the token to log out one device, then logs in again.

## 1. Logging in

The request and response bodies are the same as the website login endpoints. Only the path changes: add `/app` after `/api/v1`.

| Purpose | Method and path |
|---|---|
| Customer login (password) | `POST /api/v1/app/auth/login` |
| Customer OTP login / signup | `POST /api/v1/app/auth/otp` |
| Customer register | `POST /api/v1/app/auth/register` |
| Logout (this device) | `POST /api/v1/app/auth/logout` |

**Headers for every request:**

```
Content-Type: application/json
X-Device-Name: Samsung Galaxy A52      (recommended; shown in the device list)
```

The login response sets the session cookie `session`. Save this cookie and send it on every later request. All other APIs (cart, orders, profile and so on) are unchanged.

**CSRF:** the login, logout and `logout-other` endpoints above do not need a CSRF token. Every other state-changing request (POST, PUT, PATCH, DELETE) must send the `X-CSRF-Token` header with the value of the `csrf_token` cookie, as today. For example, `POST /api/v1/app/auth/sessions/logout` needs it.

## 2. Refused login: already on 2 devices (HTTP 409)

```json
{
  "error": true,
  "message": "You are already logged in on 2 devices. Log out from one of them to continue.",
  "activeElsewhere": true,
  "sessions": [
    {
      "id": "customer:a1",
      "type": "app",
      "device": "Redmi Note 12",
      "ip": "49.36.x.x",
      "logged_in_at": "2026-12-10T08:12:00.000Z",
      "expires_at": null,
      "current": false
    },
    {
      "id": "customer:a2",
      "type": "app",
      "device": "iPhone 13",
      "ip": "106.x.x.x",
      "logged_in_at": "2026-12-11T05:40:00.000Z",
      "expires_at": null,
      "current": false
    }
  ],
  "logout_token": "eyJhbGciOi..."
}
```

**What the app should do:**
1. Show the message and the device list. Each row shows `device` and `logged_in_at`, with a **Log out** button.
2. When the user taps **Log out** on a row, call:

```
POST /api/v1/app/auth/sessions/logout-other
{ "logout_token": "<from the 409>", "id": "customer:a1" }
```

- Success: `200 { "error": false, "data": { "logged_out": "customer:a1" } }`. Then send the same login request again.
- `401`: the token expired. It is valid for 10 minutes. Ask the user to log in again.
- `404`: that device was already logged out. Send the login request again.

## 3. "My devices" screen (user is logged in)

**List logins:**

```
GET /api/v1/app/auth/sessions
```

Response:

```json
{
  "error": false,
  "data": {
    "sessions": [
      { "id": "customer:a1", "type": "app", "device": "Redmi Note 12", "ip": "...", "logged_in_at": "...", "expires_at": null, "current": true },
      { "id": "customer:a2", "type": "app", "device": "iPhone 13", "ip": "...", "logged_in_at": "...", "expires_at": null, "current": false },
      { "id": "customer", "type": "web", "device": "Mozilla/5.0 ...", "ip": "...", "logged_in_at": "...", "expires_at": "2026-12-11T10:00:00.000Z", "current": false }
    ]
  }
}
```

- `current: true` is the device making the request. Label it "This device".
- `type: "web"` is the website login. It can be logged out from here too.
- `401` means the user is not logged in. Go to the login screen.

**Log out one login:**

```
POST /api/v1/app/auth/sessions/logout
X-CSRF-Token: <csrf_token cookie>
{ "id": "customer:a2" }
```

- Success: `200 { "error": false, "data": { "logged_out": "customer:a2", "current": false } }`
- If `current` is `true`, the user logged out this device. Clear local data and go to the login screen.
- `404`: that login was already gone. Refresh the list.

## 4. When the app gets logged out

If the user is logged out from another device, or the password changes, the next API call returns **401** (not logged in). On any 401, clear the saved cookie and show the login screen.
