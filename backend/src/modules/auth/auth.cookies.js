export const COOKIE_TRANSPORT_HEADER = "x-auth-transport";

const common = (maxAge) => ({
  httpOnly: true,
  secure: process.env.NODE_ENV === "production",
  sameSite: process.env.NODE_ENV === "production" && process.env.AUTH_COOKIE_CROSS_SITE === "true" ? "none" : "strict",
  path: "/",
  maxAge,
});

export function readCookie(req, name) {
  const header = req.get("cookie") || "";
  for (const item of header.split(";")) {
    const [key, ...rest] = item.trim().split("=");
    if (key !== name) continue;
    try {
      return decodeURIComponent(rest.join("="));
    } catch {
      return null;
    }
  }
  return null;
}

export function useCookieTransport(req) {
  return req.get(COOKIE_TRANSPORT_HEADER)?.toLowerCase() === "cookie";
}

export function setAuthCookies(res, session) {
  res.set("Cache-Control", "no-store");
  res.cookie("blumark_access", session.accessToken, common(session.expiresIn * 1000));
  res.cookie("blumark_refresh", session.refreshToken, common((session.refreshExpiresIn ?? 604800) * 1000));
}

export function clearAuthCookies(res) {
  res.set("Cache-Control", "no-store");
  for (const name of ["blumark_access", "blumark_refresh"]) {
    res.clearCookie(name, common());
  }
}

