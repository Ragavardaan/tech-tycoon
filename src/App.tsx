import { GAME_CONFIG, PRODUCTS } from "./game/config";
import { supabaseConfigured } from "./services/supabase";

export default function App() {
  return (
    <main className="shell">
      <header className="masthead"><span className="brand">TT</span><span>GYAN MITRA 2027</span><span className="version">Development build · 0.2.0</span></header>
      <section className="hero">
        <p className="eyebrow">MICROSOFT CAMPUS CLUB</p>
        <h1>TECH <span>TYCOON</span></h1>
        <p className="tagline">Build your business. Master the market. Rule the city.</p>
      </section>
      <section className="stats" aria-label="Competition settings">
        <article><strong>{GAME_CONFIG.teamCount}</strong><span>Teams</span></article>
        <article><strong>{GAME_CONFIG.durationSeconds / 60} min</strong><span>Game duration</span></article>
        <article><strong>₹{(GAME_CONFIG.startingCashPaise / 100).toLocaleString("en-IN")}</strong><span>Starting capital</span></article>
      </section>
      <section className="panel">
        <h2>Project foundation</h2>
        <p>This is the development setup screen. Gameplay and account access will be enabled in later modules.</p>
        <div className="status"><span>React + TypeScript application</span><strong className="good">Loaded</strong></div>
        <div className="status"><span>Supabase environment configuration</span><strong className={supabaseConfigured ? "good" : "warn"}>{supabaseConfigured ? "Configured" : "Not configured"}</strong></div>
        <div className="status"><span>Authentication and database schema</span><strong>Not implemented</strong></div>
        <div className="status"><span>Game engine and simulation</span><strong>Not implemented</strong></div>
        <p className="small">Configured means the project URL and publishable-key format were detected. It does not verify database connectivity or permissions.</p>
      </section>
      <section className="panel"><h2>Product catalogue</h2><div className="products">{PRODUCTS.map(p=><article key={p.id}><strong>{p.name}</strong><span>Company Level {p.unlockLevel}</span></article>)}</div></section>
      <footer>Module 2 · Foundation only</footer>
    </main>
  );
}
