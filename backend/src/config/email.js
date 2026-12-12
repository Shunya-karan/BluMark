import "dotenv/config";
import { existsSync } from "node:fs";
import { fileURLToPath } from "node:url";
import nodemailer from "nodemailer";
import AppError from "../utils/AppError.js";

const LOGO_PATH = fileURLToPath(new URL("../assets/logo.png", import.meta.url));
const LOGO_CID = "blumark-logo";

function escapeHtml(value) {
  return String(value ?? "").replace(/[&<>"']/g, (character) => ({
    "&": "&amp;",
    "<": "&lt;",
    ">": "&gt;",
    '"': "&quot;",
    "'": "&#39;",
  })[character]);
}

function formatMoney(minor = 0, currency = "INR") {
  const formatted = (Number(minor || 0) / 100).toLocaleString("en-IN", {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  });
  return currency === "INR" ? `₹${formatted}` : `${currency} ${formatted}`;
}

function formatCalendarDate(value) {
  if (!value) return "—";
  const parsed = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(parsed.getTime())) return "—";
  return new Intl.DateTimeFormat("en-IN", {
    day: "2-digit",
    month: "short",
    year: "numeric",
    timeZone: "UTC",
  }).format(parsed);
}

function statusPillStyle(status) {
  if (status === "OVERDUE") {
    return { label: "Overdue", bg: "#fee2e2", color: "#991b1b", border: "#fecaca" };
  }
  if (status === "PARTIALLY_PAID") {
    return { label: "Partially paid", bg: "#fef3c7", color: "#92400e", border: "#fde68a" };
  }
  return { label: "Upcoming", bg: "#e0f2fe", color: "#075985", border: "#bae6fd" };
}

export function isEmailConfigured() {
  return Boolean(
    process.env.GMAIL_CLIENT_ID?.trim() &&
    process.env.GMAIL_CLIENT_SECRET?.trim() &&
    process.env.GMAIL_REFRESH_TOKEN?.trim() &&
    process.env.GMAIL_SENDER_EMAIL?.trim(),
  );
}

export function assertEmailConfigured() {
  if (!isEmailConfigured()) {
    throw new AppError("Email delivery is temporarily unavailable", 503);
  }
}

export function createEmailTransport() {
  assertEmailConfigured();
  const clientId = process.env.GMAIL_CLIENT_ID.trim();
  const clientSecret = process.env.GMAIL_CLIENT_SECRET.trim();
  const refreshToken = process.env.GMAIL_REFRESH_TOKEN.trim();
  const senderEmail = process.env.GMAIL_SENDER_EMAIL.trim();
  const senderName = process.env.GMAIL_SENDER_NAME?.trim() || "BluMark";

  return { async sendMail(message) {
    const tokenResponse = await fetch("https://oauth2.googleapis.com/token", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({
        client_id: clientId,
        client_secret: clientSecret,
        refresh_token: refreshToken,
        grant_type: "refresh_token",
      }),
      signal: AbortSignal.timeout(15000),
    });
    if (!tokenResponse.ok) {
      const details = await tokenResponse.json().catch(() => ({}));
      const error = new Error("Gmail authorization failed.");
      error.code = details.error === "invalid_grant" ? "GMAIL_INVALID_GRANT" : `GMAIL_AUTH_HTTP_${tokenResponse.status}`;
      if (details.error_description) error.reason = String(details.error_description);
      throw error;
    }
    const { access_token: token } = await tokenResponse.json();
    if (!token) throw new Error("Gmail authorization returned no access token.");
    const composer = nodemailer.createTransport({ streamTransport: true, buffer: true, newline: "windows" });
    const compiled = await composer.sendMail({ ...message, from: { name: senderName, address: senderEmail } });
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

export function buildFeeReminderEmailContent({
  studentName = "Student",
  studentNumber,
  institutionName = "Your Institution",
  className,
  structureName = "Fee Assignment",
  academicYear,
  currency = "INR",
  payableMinor = 0,
  paidMinor = 0,
  outstandingMinor = 0,
  overdueMinor = 0,
  installments = [],
} = {}) {
  const hasOverdue = Number(overdueMinor || 0) > 0;
  const openInstallments = (installments || [])
    .filter((inst) => Number(inst.outstandingMinor || 0) > 0)
    .slice(0, 8);
  const hiddenCount = Math.max(
    0,
    (installments || []).filter((inst) => Number(inst.outstandingMinor || 0) > 0).length -
      openInstallments.length
  );

  const outstandingText = formatMoney(outstandingMinor, currency);
  const overdueText = formatMoney(overdueMinor, currency);
  const payableText = formatMoney(payableMinor, currency);
  const paidText = formatMoney(paidMinor, currency);
  const subject = hasOverdue
    ? `Overdue Fee Reminder (${outstandingText}) · ${structureName}`
    : `Fee Payment Reminder (${outstandingText}) · ${structureName}`;

  const metaParts = [className, academicYear, studentNumber ? `ID #${studentNumber}` : null].filter(
    Boolean
  );

  const installmentTextLines = openInstallments.map(
    (inst) =>
      `- ${inst.label} (Due ${formatCalendarDate(inst.dueOn)}): ${formatMoney(
        inst.outstandingMinor,
        currency
      )}${inst.status === "OVERDUE" ? " [OVERDUE]" : ""}`
  );

  const text = [
    `Hello ${studentName},`,
    "",
    `This is a fee payment reminder from ${institutionName} for ${structureName}${
      metaParts.length ? ` (${metaParts.join(" · ")})` : ""
    }.`,
    "",
    `Total Payable: ${payableText}`,
    `Paid So Far: ${paidText}`,
    `Outstanding Balance: ${outstandingText}`,
    ...(hasOverdue ? [`Overdue Amount: ${overdueText}`] : []),
    ...(installmentTextLines.length
      ? ["", "Open Installments:", ...installmentTextLines]
      : []),
    ...(hiddenCount > 0 ? [`+ ${hiddenCount} additional open installment(s)`] : []),
    "",
    "Open the BluMark Student app -> My Fees to view your full installment schedule, payment history, and receipts.",
    "If you have already submitted a payment (including cheque clearance), please allow time for verification or contact your institution accounts office.",
    "",
    `Regards,`,
    `${institutionName} · BluMark`,
  ].join("\n");

  const hasLogo = existsSync(LOGO_PATH);
  const logoHtml = hasLogo
    ? `<td width="56" valign="middle" style="padding-right:14px">
         <div style="width:46px;height:46px;border-radius:12px;background:#ffffff;padding:5px;box-sizing:border-box;text-align:center;box-shadow:0 2px 8px rgba(7,89,133,0.18)">
           <img src="cid:${LOGO_CID}" alt="BluMark" width="36" height="36" style="display:block;width:36px;height:36px;border-radius:8px;object-fit:contain" />
         </div>
       </td>`
    : "";

  const installmentRowsHtml = openInstallments
    .map((inst) => {
      const pill = statusPillStyle(inst.status);
      return `
        <tr>
          <td style="padding:11px 12px;border-bottom:1px solid #d9efec;font-size:13px;font-weight:600;color:#0f172a">
            ${escapeHtml(inst.label)}
          </td>
          <td style="padding:11px 12px;border-bottom:1px solid #d9efec;font-size:13px;color:#456878;white-space:nowrap">
            ${escapeHtml(formatCalendarDate(inst.dueOn))}
          </td>
          <td style="padding:11px 12px;border-bottom:1px solid #d9efec;font-size:12px">
            <span style="display:inline-block;padding:3px 9px;border-radius:999px;background:${pill.bg};color:${pill.color};border:1px solid ${pill.border};font-weight:700;font-size:11px;white-space:nowrap">
              ${pill.label}
            </span>
          </td>
          <td align="right" style="padding:11px 12px;border-bottom:1px solid #d9efec;font-size:13px;font-weight:700;color:#0f172a;font-variant-numeric:tabular-nums;white-space:nowrap">
            ${escapeHtml(formatMoney(inst.outstandingMinor, currency))}
          </td>
        </tr>`;
    })
    .join("");

  const html = `
  <div style="margin:0;padding:28px 14px;background:#eaf7f7;font-family:-apple-system,BlinkMacSystemFont,'Segoe UI',Roboto,Arial,sans-serif;color:#164e63;line-height:1.55">
    <table role="presentation" cellpadding="0" cellspacing="0" width="100%" style="max-width:600px;margin:0 auto;background:#ffffff;border:1px solid #b6e5df;border-radius:16px;overflow:hidden;border-collapse:separate">
      <tr>
        <td style="background:#0f766e;background-image:linear-gradient(125deg,#075985,#0f766e 58%,#0d9488);padding:22px 26px;color:#ffffff">
          <table role="presentation" cellpadding="0" cellspacing="0" width="100%">
            <tr>
              ${logoHtml}
              <td valign="middle">
                <div style="font-size:20px;font-weight:700;letter-spacing:-0.2px;color:#ffffff">BluMark</div>
                <div style="font-size:13px;color:#d4f8f4;margin-top:2px">${escapeHtml(institutionName)}</div>
              </td>
              <td align="right" valign="middle">
                <span style="display:inline-block;padding:5px 11px;border-radius:999px;font-size:11px;font-weight:700;letter-spacing:0.5px;text-transform:uppercase;background:${
                  hasOverdue ? "#fee2e2" : "#ccfbf1"
                };color:${hasOverdue ? "#991b1b" : "#115e59"}">
                  ${hasOverdue ? "Overdue notice" : "Fee reminder"}
                </span>
              </td>
            </tr>
          </table>
        </td>
      </tr>

      <tr>
        <td style="padding:26px">
          <h1 style="margin:0 0 10px;font-size:20px;line-height:1.3;color:#0f172a">
            Fee Payment Reminder
          </h1>
          <p style="margin:0 0 14px;font-size:14px;color:#334155">
            Hello <strong>${escapeHtml(studentName)}</strong>,
          </p>
          <p style="margin:0 0 18px;font-size:14px;color:#334155">
            This is a friendly reminder regarding your outstanding balance for
            <strong style="color:#0f172a">${escapeHtml(structureName)}</strong>${
              metaParts.length
                ? ` <span style="color:#526e78">(${escapeHtml(metaParts.join(" · "))})</span>`
                : ""
            }.
          </p>

          ${
            hasOverdue
              ? `<div style="margin:0 0 18px;padding:12px 15px;border-radius:10px;background:#fef2f2;border:1px solid #fecaca;border-left:4px solid #dc2626;color:#991b1b;font-size:13px">
                   <strong>Action required:</strong> ${escapeHtml(
                     overdueText
                   )} of your balance is currently past due. Please review and settle overdue installments at the earliest.
                 </div>`
              : ""
          }

          <div style="background:#f0fcfa;border:1px solid #b6e5df;border-radius:12px;padding:18px 20px;margin:0 0 22px">
            <div style="font-size:11px;font-weight:700;letter-spacing:0.6px;text-transform:uppercase;color:#456878">
              Total Outstanding Balance
            </div>
            <div style="margin-top:4px;font-size:28px;font-weight:800;letter-spacing:-0.4px;color:${
              hasOverdue ? "#b91c1c" : "#0f766e"
            };font-variant-numeric:tabular-nums">
              ${escapeHtml(outstandingText)}
            </div>
            <table role="presentation" cellpadding="0" cellspacing="0" width="100%" style="margin-top:14px;padding-top:12px;border-top:1px solid #cbece7">
              <tr>
                <td width="33%" style="padding-right:8px">
                  <div style="font-size:11px;color:#526e78;text-transform:uppercase">Net Payable</div>
                  <div style="font-size:14px;font-weight:700;color:#0f172a;margin-top:2px;font-variant-numeric:tabular-nums">${escapeHtml(
                    payableText
                  )}</div>
                </td>
                <td width="33%" style="padding-inline:8px">
                  <div style="font-size:11px;color:#526e78;text-transform:uppercase">Paid So Far</div>
                  <div style="font-size:14px;font-weight:700;color:#15803d;margin-top:2px;font-variant-numeric:tabular-nums">${escapeHtml(
                    paidText
                  )}</div>
                </td>
                <td width="34%" style="padding-left:8px">
                  <div style="font-size:11px;color:#526e78;text-transform:uppercase">Overdue</div>
                  <div style="font-size:14px;font-weight:700;color:${
                    hasOverdue ? "#b91c1c" : "#0f172a"
                  };margin-top:2px;font-variant-numeric:tabular-nums">${escapeHtml(
                    overdueText
                  )}</div>
                </td>
              </tr>
            </table>
          </div>

          ${
            openInstallments.length
              ? `<div style="margin:0 0 22px">
                   <div style="font-size:13px;font-weight:700;color:#0f172a;margin-bottom:8px">
                     Open Installment Schedule
                   </div>
                   <table role="presentation" cellpadding="0" cellspacing="0" width="100%" style="border:1px solid #cbece7;border-radius:10px;overflow:hidden;border-collapse:collapse">
                     <thead>
                       <tr style="background:#dcefeb">
                         <th align="left" style="padding:9px 12px;font-size:11px;font-weight:700;text-transform:uppercase;color:#456878">Installment</th>
                         <th align="left" style="padding:9px 12px;font-size:11px;font-weight:700;text-transform:uppercase;color:#456878">Due Date</th>
                         <th align="left" style="padding:9px 12px;font-size:11px;font-weight:700;text-transform:uppercase;color:#456878">Status</th>
                         <th align="right" style="padding:9px 12px;font-size:11px;font-weight:700;text-transform:uppercase;color:#456878">Balance</th>
                       </tr>
                     </thead>
                     <tbody>
                       ${installmentRowsHtml}
                     </tbody>
                   </table>
                   ${
                     hiddenCount > 0
                       ? `<p style="margin:8px 0 0;font-size:12px;color:#526e78">+ ${hiddenCount} additional open installment(s) available in the app.</p>`
                       : ""
                   }
                 </div>`
              : ""
          }

          <div style="padding:14px 16px;border-radius:10px;background:#f8fafc;border:1px solid #e2e8f0;font-size:13px;color:#334155">
            <strong style="color:#0f172a">How to view full details:</strong>
            Open the <strong>BluMark Student</strong> mobile app and go to <strong>My Fees</strong> to check your complete installment timeline, payment history, and official PDF receipts.
          </div>

          <p style="margin:20px 0 0;font-size:13px;color:#475569">
            Regards,<br />
            <strong style="color:#0f172a">${escapeHtml(institutionName)} · BluMark</strong>
          </p>
        </td>
      </tr>

      <tr>
        <td style="padding:14px 26px;background:#f0fcfa;border-top:1px solid #d9efec;font-size:12px;color:#526e78">
          If you have already submitted a payment (including cheques pending clearance), please allow time for verification or contact your institution&rsquo;s accounts office.
        </td>
      </tr>
    </table>
  </div>`;

  return {
    subject,
    text,
    html,
    attachments: hasLogo
      ? [
          {
            filename: "blumark-logo.png",
            path: LOGO_PATH,
            cid: LOGO_CID,
            contentDisposition: "inline",
          },
        ]
      : [],
  };
}

export async function sendFeeReminderEmail(email, details) {
  const transport = createEmailTransport();
  const content = buildFeeReminderEmailContent(details);
  await transport.sendMail({
    to: email,
    ...content,
  });
}

