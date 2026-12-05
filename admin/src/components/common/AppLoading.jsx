export default function AppLoading() {
  return (
    <main className="app-loading" role="status" aria-live="polite">
      <div className="app-loading-content">
        <div className="app-loading-logo">
          <img src="/images/logo.png" alt="" />
        </div>
        <p className="app-loading-name">BluMark</p>
        <p className="app-loading-subtitle">Institution administration</p>
        <div className="app-loading-progress" aria-hidden="true"><span /></div>
        <p className="app-loading-message">Preparing your workspace...</p>
      </div>
    </main>
  );
}
