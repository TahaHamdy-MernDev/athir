# Huawei HG8145V5 (Athir) Development Rules

- **Verify the live router page before implementing any feature**: Never guess Huawei HG8145V5 `.asp` paths, `set.cgi` domains, form fields, or CSRF token names. Always read and inspect the actual router `.asp` HTML/JS source first before writing client mutation code.
- **No unverified write/reset endpoints**: Never ship or trigger a `POST` request to `set.cgi`, `add.cgi`, `del.cgi`, or `reset.cgi` until its exact URL, parameters, and `x.X_HW_Token` format have been confirmed against the live router firmware page.
- **Keep write payloads exact**: Match the browser's exact form fields and ordering (with `x.X_HW_Token` as the final parameter) to avoid partial resets or silent `HTTP 403` errors.
