import { useState } from "react";
import { Navigate, useNavigate } from "react-router-dom";
import { CalendarCheck, GraduationCap, LockKeyhole, Mail, ShieldCheck } from "lucide-react";
import { useAuth } from "../../hooks/useAuth";
import api, { errorMessage } from "../../services/api";
export default function LoginPage() {
  const { user, signIn } = useAuth();
  const nav = useNavigate();
  const [form, setForm] = useState({ email: localStorage.getItem("blumark_remembered_email") || "", password: "" });
  const [remember, setRemember] = useState(() => Boolean(localStorage.getItem("blumark_remembered_email")));
  const [error, setError] = useState("");
  const [recovery, setRecovery] = useState(false);
  const [notice, setNotice] = useState("");
  const [visible, setVisible] = useState(false);
  const [saving, setSaving] = useState(false);
  if (user) return <Navigate to="/" replace />;
  const submit = async (e) => {
    e.preventDefault();
    setError("");
    setSaving(true);
    try {
      if (recovery) {
        await api.post("/auth/forgot-password", { email: form.email }, { skipAuthRefresh: true });
        setNotice("If the email is registered, you will receive password reset instructions.");
        return;
      }
      await signIn(form);
      if (remember) localStorage.setItem("blumark_remembered_email", form.email);
      else localStorage.removeItem("blumark_remembered_email");
      nav("/");
    } catch (err) {
      setError(errorMessage(err));
    } finally {
      setSaving(false);
    }
  };
  return (
    <main className="signin-shell">
      <aside className="signin-intro" aria-label="About BluMark">
        <div className="signin-intro-brand">
          <img src="/images/logo.png" alt="" />
          <div><strong>BluMark</strong><span>Institution administration</span></div>
        </div>
        <div className="signin-intro-content">
          <p className="signin-eyebrow">A clearer view of your institution</p>
          <h1>Attendance and academics, together.</h1>
          <p>Manage the people, classes and attendance records that keep your institution moving.</p>
          <ul className="signin-features">
            <li><GraduationCap aria-hidden="true" /><span><strong>People and academics</strong>Manage students, teachers and class assignments.</span></li>
            <li><CalendarCheck aria-hidden="true" /><span><strong>Attendance at a glance</strong>Review sessions and attendance records in one place.</span></li>
            <li><ShieldCheck aria-hidden="true" /><span><strong>Device management</strong>Review student device registrations and requests.</span></li>
          </ul>
        </div>
        <p className="signin-intro-footer">Built for your institution’s daily work.</p>
      </aside>
      <section className="signin-panel">
        <div className="signin-brand">
          <img src="/images/logo.png" alt="" />
          <div>
            <strong>BluMark</strong>
            <span>Institution administration</span>
          </div>
        </div>
        <form onSubmit={submit}>
          <h2 className="text-3xl font-bold text-ink">
            {recovery ? "Reset your password" : "Welcome back"}
          </h2>
          <p className="mt-2 text-slate-500">{recovery ? "Enter your email to request reset instructions." : "Sign in to manage your institution."}</p>
          {error && (
            <div className="mt-5 rounded-xl bg-rose-50 p-3 text-sm text-rose-700">{error}</div>
          )}
          <label htmlFor="email" className="label mt-7">
            Email address
          </label>
          <div className="relative">
            <Mail className="absolute left-3 top-3 text-slate-400" size={18} />
            <input
              className="input pl-10"
              id="email"
              type="email"
              required
              autoComplete="email"
              value={form.email}
              onChange={(e) => setForm({ ...form, email: e.target.value })}
            />
          </div>
          {!recovery && (
            <>
              <label htmlFor="password" className="label mt-5">
                Password
              </label>
              <div className="relative">
                <LockKeyhole className="absolute left-3 top-3 text-slate-400" size={18} />
                <input
                  className="input pl-10"
                  id="password"
                  type={visible ? "text" : "password"}
                  required
                  autoComplete="current-password"
                  value={form.password}
                  onChange={(e) => setForm({ ...form, password: e.target.value })}
                />
              </div>
              <label className="mt-3 flex items-center gap-2 text-sm">
                <input type="checkbox" checked={remember} onChange={(e) => setRemember(e.target.checked)} />
                Remember me
              </label>
              {remember && <p className="text-xs">Your browser can save your password when prompted.</p>}
              <button
                type="button"
                className="my-2 text-sm text-brand"
                aria-pressed={visible}
                onClick={() => setVisible(!visible)}
              >
                {visible ? "Hide password" : "Show password"}
              </button>
            </>
          )}
          <button disabled={saving} className="btn-primary mt-7 w-full disabled:opacity-60">
            {saving ? "Please wait…" : recovery ? "Send reset instructions" : "Sign in"}
          </button>
          <button
            type="button"
            className="mt-3 text-brand"
            onClick={() => {
              setRecovery(!recovery);
              setNotice("");
              setError("");
            }}
          >
            {recovery ? "Back to sign in" : "Forgot password?"}
          </button>
          <p role="status">{notice}</p>
          <p className="mt-5 text-center text-xs text-slate-400">
            <a href="/help">Help &amp; support</a>
          </p>
        </form>
      </section>
    </main>
  );
}
