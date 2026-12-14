# Security

## Model

The API is stateless and secured with JWT bearer tokens.

- Credentials are accepted only in the `Authorization: Bearer` header. There are no sessions, authentication cookies, form login, or HTTP Basic.
- CSRF protection is disabled on purpose, because the browser never attaches the bearer token automatically. If the token is ever moved to a cookie, this decision must be revisited and CSRF re-enabled.
- Method security is enabled (`@EnableMethodSecurity`), so controllers and services can restrict access with `@PreAuthorize`.
- Unauthenticated requests receive `401`; authenticated requests without the required role receive `403`.

## Public endpoints

| Path | Access |
|---|---|
| `OPTIONS /**` | Public (CORS preflight) |
| `/actuator/health`, `/actuator/health/**` | Public |
| `/api/auth/login`, `/api/auth/refresh`, `/api/auth/register` | Public |
| Other `/actuator/**` | `ADMIN` |
| Everything else, including `/api/auth/logout` | Authenticated |

Exposed actuator endpoints: `health`, `info`, `metrics`, and `modules`.

## Roles

The roles used by the code are `ADMIN`, `ORGANIZER`, and `USER`. Management operations (imports, planning changes, audit reports, and field opening hours) require `ADMIN` or `ORGANIZER`. Many services also enforce the role themselves, so the restriction holds even if a service is called from another entry point.

## Tokens

Token settings come from the `security.jwt` properties: `secret`, `accessTokenExpirationSeconds`, and `refreshTokenExpirationSeconds`. The secret must be provided through the environment and never committed. Refresh tokens are handled by a dedicated hashing service, and `/api/auth/logout` receives the refresh token to end the session.

The Flutter client stores tokens with `flutter_secure_storage` and clears them when the session expires.

## CORS

`CorsConfig` allows:
- Origins: `http://localhost:*` and `http://127.0.0.1:*`.
- Methods: `GET`, `POST`, `PUT`, `PATCH`, `DELETE`, and `OPTIONS`.
- Headers: `Authorization`, `Content-Type`, `Accept`, `Origin`, and `X-Requested-With`.
- Credentials allowed; exposed headers `Authorization` and `Location`; preflight cache of one hour.

The production web origin must be added before deploying the web client.

## Input handling

- CSV imports reject control characters and cells starting with `=`, `+`, `-`, or `@`, enforce a size limit, and require a content hash on confirmation (see [../imports/README.md](../imports/README.md)).
- SQL built by hand uses named parameters; identifiers coming from the client are validated before being used in a request path.

## Points to review

- `/api/auth/register` is public. Review which role a new account receives and whether registration should stay open outside development.
- Some controllers, for example the scheduling update controller, rely on the global "authenticated" rule at the controller level. Confirm that the services behind them enforce the intended roles.
