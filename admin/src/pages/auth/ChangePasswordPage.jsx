import { useState } from "react";
import { useAuth } from "../../hooks/useAuth";
import { authService } from "../../services/authService";
import { errorMessage } from "../../services/api";

export default function ChangePasswordPage() {
  const { setUser, signOut } = useAuth();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState("");

  const submit = async (event) => {
    event.preventDefault();
    const fields = new FormData(event.currentTarget);
    const newPassword = fields.get("newPassword");
    if (newPassword !== fields.get("confirmPassword")) {
      setError("The new passwords must match.");
      return;
    }
    setError("");
    setBusy(true);
    try {
      await authService.changePassword({
        currentPassword: fields.get("currentPassword"),
        newPassword,
      });
      setUser(null);
    } catch (requestError) {
      setError(errorMessage(requestError));
    } finally {
      setBusy(false);
    }
  };

  return (
    <main className="grid min-h-screen place-items-center bg-slate-50 p-6">
      <form onSubmit={submit} className="card w-full max-w-md p-6">
        <h1 className="text-2xl font-bold text-ink">Change your temporary password</h1>
        <p className="mt-2 text-sm text-slate-600">Use at least 12 characters. Sign in again after saving.</p>
        {error && <p className="mt-4 text-sm text-rose-700" role="alert">{error}</p>}
        <label className="label mt-5">
          Current password
          <input className="input mt-1" name="currentPassword" type="password" autoComplete="current-password" maxLength={128} required />
        </label>
        <label className="label mt-4">
          New password
          <input className="input mt-1" name="newPassword" type="password" autoComplete="new-password" minLength={12} maxLength={128} required />
        </label>
        <label className="label mt-4">
          Confirm new password
          <input className="input mt-1" name="confirmPassword" type="password" autoComplete="new-password" minLength={12} maxLength={128} required />
        </label>
        <button className="btn-primary mt-5 w-full" disabled={busy}>
          {busy ? "Saving…" : "Change password"}
        </button>
        <button type="button" className="mt-4 w-full text-sm text-slate-600" disabled={busy}
          onClick={() => signOut().catch((requestError) => setError(errorMessage(requestError)))}>
          Sign out
        </button>
      </form>
    </main>
  );
}
