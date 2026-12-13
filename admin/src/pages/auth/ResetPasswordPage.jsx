import { useState } from "react";
import { Link } from "react-router-dom";
import api from "../../services/api";

export default function ResetPasswordPage({ activation = false }) {
  const [token] = useState(() => new URLSearchParams(window.location.hash.slice(1)).get("token") || new URLSearchParams(window.location.search).get("token") || "");
  const [password, setPassword] = useState("");
  const [confirmation, setConfirmation] = useState("");
  const [saving, setSaving] = useState(false);
  const [error, setError] = useState("");
  const [complete, setComplete] = useState(false);

  async function submit(event) {
    event.preventDefault();
    if (saving) return;
    if (password.length < 12 || password.length > 128) {
      setError("Your password must be between 12 and 128 characters.");
      return;
    }
    if (password !== confirmation) {
      setError("The passwords do not match.");
      return;
    }
    setSaving(true);
    setError("");
    try {
      await api.post(activation ? "/auth/activation/complete" : "/auth/reset-password", activation ? { token, password } : { token, newPassword: password }, { skipAuthRefresh: true });
      setPassword("");
      setConfirmation("");
      setComplete(true);
      window.history.replaceState(window.history.state, "", window.location.pathname);
    } catch (err) {
      setError(err.response?.status === 400 || err.response?.status === 422
        ? "This link is invalid, expired, or already used. Please request a new one."
        : "Unable to save your password right now. Please try again.");
    } finally {
      setSaving(false);
    }
  }

  return (
    <main className="app-loading">
      <section className="signin-panel" aria-labelledby="reset-title">
        <div className="signin-brand">
          <img src="/images/logo.png" alt="" />
          <div><strong>BluMark</strong><span>Account security</span></div>
        </div>
        <h1 id="reset-title" className="text-2xl font-bold text-ink">{complete ? (activation ? "Account activated" : "Password updated") : (activation ? "Create your password" : "Choose a new password")}</h1>
        {complete ? (
          <p className="mt-4" role="status">Your password has been changed. Return to your Student or Teacher app and sign in, or use the admin sign-in page if you are an administrator.</p>
        ) : !token ? (
          <p className="mt-4" role="alert">This link is missing or invalid. Please request a new one from the app or sign-in page.</p>
        ) : (
          <form onSubmit={submit}>
            <p className="mt-2 text-slate-500">Enter a new password of at least 12 characters.</p>
            {error && <p className="mt-4 rounded-xl bg-rose-50 p-3 text-sm text-rose-700" role="alert">{error}</p>}
            <label className="label mt-6" htmlFor="new-password">New password</label>
            <input id="new-password" className="input" type="password" autoComplete="new-password" minLength={12} maxLength={128} required value={password} onChange={(e) => setPassword(e.target.value)} />
            <label className="label mt-5" htmlFor="confirm-password">Confirm new password</label>
            <input id="confirm-password" className="input" type="password" autoComplete="new-password" minLength={12} maxLength={128} required value={confirmation} onChange={(e) => setConfirmation(e.target.value)} />
            <button className="btn-primary mt-7 w-full" disabled={saving}>{saving ? "Updating password…" : "Update password"}</button>
          </form>
        )}
        <p className="mt-6 text-sm"><Link className="text-brand underline" to="/login">Admin sign in</Link></p>
      </section>
    </main>
  );
}
