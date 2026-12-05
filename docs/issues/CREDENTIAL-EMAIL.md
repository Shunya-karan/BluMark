# Credential email delivery and resend

## Context

Account creation can succeed while delivery fails. The user configured Gmail OAuth and reported that delivery was working. The styled credential message needs a real inbox check after deployment.

## Previous issues

- Render's SMTP port restrictions motivated switching to Gmail's HTTPS API.
- A resend implementation cleared the temporary-password requirement incorrectly. The current local code includes handling for that state.
- A Gmail OAuth client configuration returned an authorization error; the user subsequently configured a web client and reported successful delivery.

## Still to verify or improve

- Confirm the deployed code and environment match the intended version.
- Test first login and password change for a newly provisioned account.
- Address the risk that a failed resend leaves a new password stored but undelivered.
- Review Gmail token expiry, limits, delivery monitoring, and recovery.

Never place OAuth secrets, email addresses, passwords, or production logs in this file.
