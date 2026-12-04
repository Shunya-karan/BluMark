import "dotenv/config";
import nodemailer from "nodemailer";
import AppError from "../utils/AppError.js";

export function isEmailConfigured() {
  return Boolean(
    process.env.GMAIL_CLIENT_ID &&
    process.env.GMAIL_CLIENT_SECRET &&
    process.env.GMAIL_REFRESH_TOKEN &&
    process.env.GMAIL_SENDER_EMAIL,
  );
}

export function assertEmailConfigured() {
  if (!isEmailConfigured()) {
    throw new AppError("Email delivery is temporarily unavailable", 503);
  }
}

export function createEmailTransport() {
  assertEmailConfigured();
  return { async sendMail(message) {
    const tokenResponse = await fetch("https://oauth2.googleapis.com/token", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ client_id: process.env.GMAIL_CLIENT_ID, client_secret: process.env.GMAIL_CLIENT_SECRET, refresh_token: process.env.GMAIL_REFRESH_TOKEN, grant_type: "refresh_token" }),
      signal: AbortSignal.timeout(15000),
    });
    if (!tokenResponse.ok) {
      const details = await tokenResponse.json().catch(() => ({}));
      const error = new Error("Gmail authorization failed.");
      error.code = details.error === "invalid_grant" ? "GMAIL_INVALID_GRANT" : `GMAIL_AUTH_HTTP_${tokenResponse.status}`;
      throw error;
    }
    const { access_token: token } = await tokenResponse.json();
    if (!token) throw new Error("Gmail authorization returned no access token.");
    const composer = nodemailer.createTransport({ streamTransport: true, buffer: true, newline: "windows" });
    const compiled = await composer.sendMail({ ...message, from: { name: process.env.GMAIL_SENDER_NAME || "BluMark", address: process.env.GMAIL_SENDER_EMAIL } });
    const response = await fetch("https://gmail.googleapis.com/gmail/v1/users/me/messages/send", {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      body: JSON.stringify({ raw: compiled.message.toString("base64url") }),
      signal: AbortSignal.timeout(15000),
    });
    if (!response.ok) {
      const error = new Error("Gmail delivery failed.");
      error.code = `GMAIL_SEND_HTTP_${response.status}`;
      throw error;
    }
  } };
}

async function sendLink({ email, subject, path, rawToken, intro }) {
  const transport = createEmailTransport();
  const frontend = process.env.FRONTEND_URL?.split(",")[0]?.trim();
  if (!frontend) { const error = new Error("FRONTEND_URL is missing."); error.code = "EMAIL_FRONTEND_URL_MISSING"; throw error; }
  const url = new URL(path, frontend);
  url.searchParams.set("token", rawToken);
  await transport.sendMail({
    to: email,
    subject,
    text: `${intro}\n\n${url.toString()}\n\nIf you did not request this, ignore this message.`,
  });
}

export function sendActivationEmail(email, rawToken) {
  return sendLink({
    email,
    subject: "Activate your Blu-Mark account",
    path: "/auth/activate",
    rawToken,
    intro: "Use this one-time link to activate your Blu-Mark account and set your password.",
  });
}


export function sendPasswordResetEmail(email, rawToken) {
  return sendLink({
    email,
    subject: "Reset your Blu-Mark password",
    path: "/auth/reset-password",
    rawToken,
    intro: "Use this one-time link to reset your Blu-Mark password.",
  });
}

export async function sendProvisionedUserCredentials(email, { fullName, temporaryPassword }) {
  const transport = createEmailTransport();
  const escapeHtml = (value) => String(value).replace(/[&<>"']/g, (character) => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
  })[character]);

  const text = `Hello ${fullName},

Your institution administrator has created your BluMark account.

Open your BluMark Student or Teacher app and sign in using these credentials:

Email: ${email}

Temporary Password: ${temporaryPassword}

After signing in, change your temporary password when prompted.

Please do not share your credentials with anyone.

Regards,
BluMark Team`;

  const html = `
    <div style="margin:0;padding:32px 16px;background:#eaf7f7;font-family:Arial,sans-serif;color:#164e63;line-height:1.6">
      <div style="max-width:560px;margin:auto;background:#ffffff;border:1px solid #b6e5df;border-radius:14px;overflow:hidden">
        <div style="background:#0f766e;color:#ffffff;padding:24px 28px">
          <div style="font-size:22px;font-weight:bold;letter-spacing:.3px">BluMark</div>
          <div style="font-size:13px;color:#d4f8f4">Your institution attendance account</div>
        </div>
        <div style="padding:28px">
          <h1 style="font-size:22px;line-height:1.3;margin:0 0 16px;color:#164e63">Welcome to BluMark</h1>
          <p>Hello ${escapeHtml(fullName)},</p>
          <p>Your institution administrator has created your account. Open your BluMark Student or Teacher app and sign in using the credentials below.</p>
          <div style="background:#f0fcfa;border:1px solid #b6e5df;border-radius:10px;padding:16px 20px;margin:24px 0">
            <div style="font-size:12px;color:#526e78;text-transform:uppercase">Email address</div>
            <div style="font-weight:bold;overflow-wrap:anywhere">${escapeHtml(email)}</div>
            <div style="font-size:12px;color:#526e78;text-transform:uppercase;margin-top:12px">Temporary password</div>
            <div style="font-weight:bold;overflow-wrap:anywhere">${escapeHtml(temporaryPassword)}</div>
          </div>
          <div style="background:#fff8e8;border-left:4px solid #d97706;padding:12px 16px;color:#713f12">
            <strong>Change your password:</strong> After signing in, change your temporary password when prompted. Do not share your credentials.
          </div>
          <p style="margin-top:24px">Regards,<br><strong>The BluMark team</strong></p>
        </div>
        <div style="padding:16px 28px;background:#f0fcfa;color:#526e78;font-size:12px">If you did not expect this account, please contact your institution administrator.</div>
      </div>
    </div>`;

  await transport.sendMail({
    to: email,
    subject: "Your BluMark account is ready",
    text,
    html,
  });
}

