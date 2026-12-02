import { resolveAuthenticatedContext } from "../modules/auth/auth.service.js";
import { readCookie, useCookieTransport } from "../modules/auth/auth.cookies.js";
import AppError from "../utils/AppError.js";
import catchAsync from "../utils/catchAsync.js";

const authenticate = catchAsync(async (req, _res, next) => {
  const match = /^Bearer\s+([^\s]+)$/i.exec(req.get("authorization") ?? "");
  const token = match?.[1] || (useCookieTransport(req) ? readCookie(req, "blumark_access") : null);
  if (!token) throw new AppError("Authentication required", 401);

  const deviceIdentifier = req.get("x-student-device");
  const context = deviceIdentifier
    ? await resolveAuthenticatedContext(token, deviceIdentifier)
    : await resolveAuthenticatedContext(token);
  req.authUser = context.authUser;
  req.accessToken = token;
  req.sessionId = context.sessionId;
  req.user = context.user;
  req.institutionId = context.institutionId;

  const mustChangePassword = context.user.credential?.mustChangePassword;
  if (mustChangePassword) {
    const safePath = req.originalUrl.split("?")[0];
    const isAllowed =
      safePath.endsWith("/auth/logout") ||
      safePath.endsWith("/auth/change-password") ||
      safePath.endsWith("/auth/me");

    if (!isAllowed) {
      throw new AppError("You must change your temporary password before continuing", 403);
    }
  }

  next();
});

export default authenticate;

