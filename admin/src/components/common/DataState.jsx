export function Loading() {
  return <div role="status" className="py-12 text-center text-sm text-slate-500"><img className="mx-auto mb-2 h-8" src="/images/logo.png" alt="" />Loading…</div>;
}
export function ErrorState({ message }) {
  return (
    <div role="alert" className="rounded-xl border border-rose-100 bg-rose-50 p-4 text-sm text-rose-700">
      {message}
    </div>
  );
}
