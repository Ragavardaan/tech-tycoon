import { useEffect, useState } from "react";
import { GAME_CONFIG, PRODUCTS } from "./game/config";
import { supabase, supabaseConfigured } from "./services/supabase";

type Health = "checking" | "verified" | "failed" | "not-configured";

export default function App() {
  const [health, setHealth] = useState<Health>(supabaseConfigured ? "checking" : "not-configured");
  const [attempt, setAttempt] = useState(0);
  useEffect(() => {
    if (!supabase) return;
    const client = supabase;
    const controller = new AbortController();
    let active = true;
    setHealth("checking");
    const timer = window.setTimeout(() => {
      if (active) setHealth("failed");
      controller.abort();
    }, 10000);
    void (async () => {
      try {
        const { data, error } = await client.rpc("tt_schema_version").abortSignal(controller.signal);
        if (active && !controller.signal.aborted) setHealth(!error && data === 3 ? "verified" : "failed");
      } catch {
        if (active && !controller.signal.aborted) setHealth("failed");
      } finally {
        window.clearTimeout(timer);
      }
    })();
    return () => {
      active = false;
      window.clearTimeout(timer);
      controller.abort();
    };
  }, [attempt]);
  const healthText: Record<Health, string> = {
    checking: "Checking…",
    verified: "Connected · Schema 3",
    failed: "Not verified",
    "not-configured": "Not configured",
  };
  return (
    <main className="shell">
      <header className="masthead"><span className="brand">TT</span><span>GYAN MITRA 2027</span><span className="version">Development build · Module 3</span></header>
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
        <div className="status" aria-live="polite"><span>Supabase database connectivity</span><strong className={health === "verified" ? "good" : health === "failed" ? "warn" : ""}>{healthText[health]}</strong></div>
        {health === "failed" && <p><button type="button" onClick={() => setAttempt(n => n + 1)}>Retry database check</button></p>}
        <div className="status"><span>Authentication and team accounts</span><strong>Not implemented</strong></div>
        <div className="status"><span>Game engine and simulation</span><strong>Not implemented</strong></div>
        <p className="small">Connected · Schema 3 verifies the read-only database health endpoint. Team-level permissions and gameplay require separate testing.</p>
      </section>
      <section className="panel"><h2>Product catalogue</h2><div className="products">{PRODUCTS.map(p=><article key={p.id}><strong>{p.name}</strong><span>Company Level {p.unlockLevel}</span></article>)}</div></section>
      <footer>Module 3 · Database foundation only</footer>
    </main>
  );
}
