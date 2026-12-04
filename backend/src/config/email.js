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
  const frontend = process.env.FRONTEND_URL?.split(",")[0]?.trim();
  if (!frontend) { const error = new Error("FRONTEND_URL is missing."); error.code = "EMAIL_FRONTEND_URL_MISSING"; throw error; }
  const url = new URL("/auth/login", frontend);

  const text = `Hello ${fullName},

Your Blu-Mark account has been successfully created by your institution administrator.

Your login credentials are:

Email: ${email}

Temporary Password: ${temporaryPassword}

Login URL: ${url.toString()}

For security reasons, you must change your temporary password immediately after your first login.

Please do not share your credentials with anyone.

Regards,
Blu-Mark Team`;

  const html = `
    <p>Hello ${fullName},</p>
    <p>Your Blu-Mark account has been successfully created by your institution administrator.</p>
    <p>Your login credentials are:</p>
    <ul>
      <li><strong>Email:</strong> ${email}</li>
      <li><strong>Temporary Password:</strong> ${temporaryPassword}</li>
    </ul>
    <p><a href="${url.toString()}">Login URL</a></p>
    <p>For security reasons, you must change your temporary password immediately after your first login.</p>
    <p>Please do not share your credentials with anyone.</p>
    <p>Regards,<br/>Blu-Mark Team</p>
  `;

  await transport.sendMail({
    to: email,
    subject: "Your Blu-Mark Account Has Been Created",
    text,
    html,
  });
}

