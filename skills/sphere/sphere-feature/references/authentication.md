# Authentication and Permissions

How to put a route behind a login, read the caller, add a role, and extend the login that the
layouts ship. Reuse these packages; do not add another JWT library or write auth middleware.

| Need | Use |
|------|-----|
| Sign and verify tokens | `sphere/server/auth/jwtauth` |
| Reject requests without a valid token (401) | `auth.NewAuthMiddleware` in `sphere/server/middleware/auth` |
| Reject callers without a role (403) | `auth.NewPermissionMiddleware` with `sphere/server/auth/acl` |
| Read the caller in a service | `authorizer.ContextUtils` in `sphere/server/auth/authorizer` |
| Hash and check passwords | `secure.CryptPassword`, `secure.IsPasswordMatch` in `sphere/utils/secure` |
| Sign in with GitHub or OpenID Connect | `sphere/server/auth/oauth`, from sphere v0.1.0; steps: https://go-sphere.github.io/docs/guides/oauth-sign-in/ |
| Limit login attempts | `sphere/server/middleware/ratelimiter` with `selector` and `httpz.MatchOperation` |

## What Each Layout Has

| Layout | Authentication |
|--------|----------------|
| `standard` | Dashboard login with access and refresh tokens, sessions, cookie, and roles; API password login with one token |
| `telegram` | The same dashboard login |
| `orm` | Verifies JWTs only; no login, no token issuance |
| `simple` | None |

Read the layout's `AGENTS.md` first. Route groups are built in `internal/server/<module>/web.go`,
login logic is in `internal/service/<module>/auth.go`.

## Protect a Service

Choose the group when you register the generated service in `web.go`:

```go
needAuthRoute := api.Group("/", authMiddleware)
reportRoute := needAuthRoute.Group("/", auth.NewPermissionMiddleware[int64](dash.PermissionReports, w.acl))

dashv1.RegisterReportServiceHTTPServer(reportRoute, w.service) // login and permission
sharedv1.RegisterTestServiceHTTPServer(needAuthRoute, w.sharedSvc) // login only
```

The groups apply to a whole proto service. When only some methods are public, split them into a
second proto service.

## Read the Caller

```go
uid, err := authorizer.ContextUtils[int64]{}.GetCurrentID(ctx)
if err != nil {
    return nil, err // renders 401
}
```

- Take the user ID from the context, never from a request field.
- Filter by owner in the query (`Where(order.UserID(uid))`), or call `CheckAuthID(ctx, row.UserID)`
  after loading. A valid login does not prove that the row belongs to the caller.
- Pass your own values from middleware with `ctx.SetContext(context.WithValue(ctx.Context(), key, value))`.
  A service cannot see values stored with `ctx.Set`.
- Use the ID type of the middleware (`int64` in the layouts). With another type every lookup fails.

## Add a Permission or a Role

1. Add the constant next to the other `Permission…` constants in the dash service package. The layouts have
   one per management service.
2. Add it to `Permissions` in the same file: login and refresh report from this list what the user may do, and
   the dashboard shows only that. Then add it to the roles in `Roles` that should have it. A new role is an entry
   there. In an older project without `Roles`, call `acl.Allow(role, permission)` in `initDefaultRolesACL`.
   Names match exactly.
3. Create a group with `NewPermissionMiddleware[int64](permission, w.acl)` inside `needAuthRoute`. What
   everyone may do with their own data, such as `AccountService`, goes into `needAuthRoute` itself.
4. Store the role on the account. The dashboard reads the session and the roles from the database on every
   request (`Authenticate` in `internal/service/dash/auth.go`), so a removed role or a revoked session
   takes effect at once. An older project without `Authenticate` trusts the token until it expires; copy the
   method from `sphere-layout` and pass it to the auth middleware in `web.go`.
5. The API login has no session. Its token keeps the old roles for its whole life; when a removed role must
   stop working at once, check the account in the database on that route.

Never call `Allow` while requests are served; it is not safe for concurrent use.

## Add a Login Method

1. Add a method to the auth service proto and regenerate.
2. Resolve the credential to a local user row.
3. Reuse the layout's token step: `issueUserToken` in the API service, `createAdminToken` in the
   dashboard.
4. Add the generated `Operation*` constant to the `httpz.MatchOperation` call that selects the rate
   limiter. It panics at startup when the operation belongs to another service.

```go
authRoute.Use(selector.NewSelectorMiddleware(
    selector.MatchFunc(httpz.MatchOperation(
        authRoute.BasePath(), dashv1.EndpointsAuthService[:],
        dashv1.OperationAuthServiceLoginWithPassword,
        dashv1.OperationAuthServiceRefreshToken,
    )),
    ratelimiter.NewRateLimiterByClientIP(time.Second, 5, time.Hour),
)...)
```

The limit is per client IP and per process. Behind a proxy it needs `trusted_proxies` in the
config, or all clients share one bucket.

## Browser Sessions

Requests that cannot set a header (page loads, `<img>`, EventSource) use the `auth_token` cookie
that the login sets. To add this to a layout without it, copy `NewSessionMetaData` and the loader in
`internal/server/dash` of `sphere-layout`.

- Keep the cookie `HttpOnly`, `SameSite=Lax`, and `Secure` behind TLS.
- Log out through the server endpoint. A script cannot delete an `HttpOnly` cookie.
- Read the cookie for `GET` only, as the loader in `sphere-layout` does. `SameSite=Lax` does not stop a
  `POST` from another subdomain of the same site.
- Do not change data in a `GET`: other sites can trigger one with the cookie attached.
- A plain JWT stays valid until it expires. The dashboard token ends with its session row, because
  `Authenticate` checks the row on every request.

## Test It

Send requests through the engine with `httpx.AsTestRequester`, with a token signed by the same
`JwtAuth`. Cover each new protected route with no token (401), a token without the role (403), and a
token with it (200). `internal/pkg/httpsrv/httpsrv_test.go` in the layout shows such a request;
`internal/server/dash/web_test.go` tests the whole login over a real connection.

## Rules

1. Give the access token and the refresh token different secrets, or one passes as the other.
2. Load secrets from the config, where `"${NAME}"` reads an environment variable. A generated secret logs
   everybody out at each restart.
3. Give every token an expiry; `jwtauth.NewRBACClaims` sets it, and a token without one is rejected.
4. Answer an unknown user and a wrong password with the same error.
5. Ignore password and secret fields in bind and map registration, and never log a token.
6. Put `NewPermissionMiddleware` inside the authenticated group, or every request gets a 403.
