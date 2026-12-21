import { useEffect, useState } from "react";
import type { FormEvent } from "react";
import type { Session, SupabaseClient } from "@supabase/supabase-js";
import { supabase } from "./services/supabase";
import { loadProfile, UnassignedAccount, verifyPermissions } from "./auth/api";
import type { PermissionReport } from "./auth/api";
import { canOpen, formatMoney, parseRoute, routeFor, usernameToEmail } from "./auth/model";
import type { Profile } from "./auth/model";
import "./auth/auth.css";
import { EnginePanel } from "./engine/EnginePanel";

type Access =
  | { userId: string; state: "loading" }
  | { userId: string; state: "ready"; profile: Profile }
  | { userId: string; state: "denied" | "error"; message: string };

function Header() {
  return <header className="tt-header"><span className="tt-logo">TT</span><span>TECH TYCOON <small>GYAN MITRA 2027</small></span><span className="tt-dev">MODULE 5 · SIMULATION ENGINE</span></header>;
}
function Login({client}: {client:SupabaseClient}) {
  const [username,setUsername]=useState("");
  const [password,setPassword]=useState("");
  const [show,setShow]=useState(false);
  const [busy,setBusy]=useState(false);
  const [error,setError]=useState("");
  async function submit(e:FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (busy) return;
    const email=usernameToEmail(username);
    if (!email) {setError("Enter your issued username (team01–team15 or admin).");return;}
    setBusy(true); setError("");
    try {
      const {error: signInError}=await client.auth.signInWithPassword({email,password});
      if (signInError) setError("Unable to sign in. Check your assigned username and password, or contact the event organizer.");
      else setPassword("");
    } catch {
      setError("Unable to connect. Check your network and try again.");
    } finally {setBusy(false);}
  }
  return <section className="tt-login-layout">
    <div className="tt-intro"><p className="eyebrow">MICROSOFT CAMPUS CLUB</p><h1>Build your<br/>next <span>empire.</span></h1><p>Run your technology company, respond to market changes and compete for the top spot.</p><div className="tt-brief"><span><strong>15</strong> companies</span><span><strong>90</strong> minutes</span><span><strong>₹10L</strong> initial capital</span></div></div>
    <form onSubmit={submit} className="tt-login-card">
      <h2>Sign in</h2><p>Use the account issued by your event organizer.</p>
      <label htmlFor="tt-username">Username</label>
      <input id="tt-username" autoComplete="username" autoCapitalize="none" spellCheck={false} required disabled={busy} value={username} onChange={e=>setUsername(e.target.value)} placeholder="Your assigned username"/>
      <label htmlFor="tt-password">Password</label>
      <div className="tt-password"><input id="tt-password" type={show?"text":"password"} required autoComplete="current-password" disabled={busy} value={password} onChange={e=>setPassword(e.target.value)} placeholder="Enter password"/><button type="button" onClick={()=>setShow(v=>!v)} aria-label={show?"Hide password":"Show password"}>{show?"Hide":"Show"}</button></div>
      {error && <p className="tt-error" role="alert">{error}</p>}
      <button className="tt-primary" type="submit" disabled={busy}>{busy?"Signing in…":"Sign in"}</button>
      <p className="tt-note">Accounts are issued privately. No public registration.</p>
    </form>
  </section>;
}
function PermissionCheck({client,profile}:{client:SupabaseClient;profile:Profile}) {
  const [checks,setChecks]=useState<PermissionReport|null>(null);
  const [busy,setBusy]=useState(false);
  const [error,setError]=useState("");
  async function run() {
    if (busy) return;
    setBusy(true);setError("");setChecks(null);
    try {setChecks(await verifyPermissions(client,profile));}
    catch {setError("Verification could not complete. Try again.");}
    finally {setBusy(false);}
  }
  if (profile.competition.status!=="waiting") return null;
  return <section className="tt-panel">
    <h2>Development access check</h2><p>Read-only check using your actual signed-in account. No game state will change.</p>
    <button type="button" className="tt-secondary" disabled={busy} onClick={()=>void run()}>{busy?"Checking…":"Verify account access"}</button>
    {error && <p role="alert" className="tt-error">{error}</p>}
    {checks && <div aria-live="polite"><p><strong>{checks.filter(c=>c.passed).length}/{checks.length} passed</strong></p>{checks.map(c=><div className="tt-check" key={c.label}><span>{c.label}</span><strong className={c.passed?"tt-good":"tt-error"}>{c.passed?"PASS":"FAIL"}</strong></div>)}</div>}
  </section>;
}
function CompanyRegistration({client,profile,onReload}:{client:SupabaseClient;profile:Profile;onReload:()=>void}) {
  const [name,setName]=useState("");
  const [busy,setBusy]=useState(false);
  const [error,setError]=useState("");
  async function submit(e:FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if(busy) return;
    const chosen=name.trim();
    if(chosen.length<2 || chosen.length>40){setError("Enter a company name of 2–40 characters.");return;}
    setBusy(true);setError("");
    try {
      const result=await client.rpc("tt_register_company_name",{p_session_id:profile.competition.id,p_name:chosen});
      if(result.error) {
        const message=result.error.message;
        setError(["Company name already taken","Company name already registered","Registration is closed"].includes(message)
          ?message:"Unable to register the company name. Check the connection or refresh access.");
      } else onReload();
    } catch {setError("Connection problem. Retry or refresh access.");}
    finally {setBusy(false);}
  }
  return <form className="tt-panel tt-register" onSubmit={submit}>
    <h2>Name your company</h2><p>Choose a unique name for this competition. You cannot change it after submitting.</p>
    <label htmlFor="tt-company-name">Company name</label>
    <input id="tt-company-name" value={name} onChange={e=>setName(e.target.value)} disabled={busy} minLength={2} maxLength={40} required placeholder="Enter company name"/>
    {error&&<p className="tt-error" role="alert">{error}</p>}
    <button className="tt-primary" type="submit" disabled={busy}>{busy?"Registering…":"Create company"}</button>
  </form>;
}
function ResetControl({client,profile,onReload}:{client:SupabaseClient;profile:Profile;onReload:()=>void}) {
  const [confirm,setConfirm]=useState(false);
  const [busy,setBusy]=useState(false);
  const [error,setError]=useState("");
  if(profile.membership.role!=="admin" || profile.competition.status!=="results_published")return null;
  async function reset() {
    if(!confirm || busy)return;
    setBusy(true);setError("");
    try {
      const result=await client.rpc("tt_reset_competition",{p_session_id:profile.competition.id});
      if(result.error) setError("Reset could not complete. Confirm results are published, all 15 results exist and no market event is open.");
      else onReload();
    }catch{setError("Connection problem. Refresh access before retrying.");}
    finally{setBusy(false);}
  }
  return <section className="tt-panel"><h2>Prepare next competition</h2><p>Keep published results. All 15 teams will receive fresh unnamed companies with initial resources.</p>
    {!confirm?<button className="tt-secondary" type="button" onClick={()=>setConfirm(true)}>Reset game</button>:
      <div className="tt-actions"><button className="tt-secondary" type="button" disabled={busy} onClick={()=>setConfirm(false)}>Cancel</button><button className="tt-secondary" type="button" disabled={busy} onClick={()=>void reset()}>{busy?"Preparing…":"Confirm reset"}</button></div>}
    {error&&<p className="tt-error" role="alert">{error}</p>}
  </section>;
}
function WaitingRoom({client,profile,onLogout,onReload,logoutBusy,logoutError}:{client:SupabaseClient;profile:Profile;onLogout:()=>void;onReload:()=>void;logoutBusy:boolean;logoutError:string}) {
  const admin=profile.membership.role==="admin";
  const company=admin?null:profile.companies[0];
  return <div className="tt-room">
    <section className="tt-room-top">
      <div><p className="eyebrow">{admin?"ADMINISTRATOR":"TEAM ACCOUNT"}</p><h1>{admin?"Competition control":company?.name??"Company registration"}</h1><p>{profile.competition.name} · {profile.competition.status.replaceAll("_"," ")}</p></div>
      <div className="tt-actions"><button className="tt-secondary" type="button" onClick={onReload} disabled={logoutBusy}>Refresh access</button><button className="tt-secondary" type="button" onClick={onLogout} disabled={logoutBusy}>{logoutBusy?"Signing out…":"Sign out"}</button></div>
    </section>
    {logoutError && <p role="alert" className="tt-error">{logoutError}</p>}
    {!admin && company?.name===null && profile.competition.status==="waiting" &&
      <CompanyRegistration client={client} profile={profile} onReload={onReload}/>}
    <ResetControl client={client} profile={profile} onReload={onReload}/>
    <EnginePanel key={profile.competition.id} client={client} profile={profile}/>
    {profile.competition.status==="waiting"&&<section className="tt-wait"><strong>Waiting for business controls</strong><span>The server engine is available after SQL verification. Team actions arrive in Module 6.</span></section>}
    {profile.competition.status==="waiting" && (admin ? <section className="tt-panel"><h2>Authorized company roster</h2><p>{profile.companies.filter(c=>c.name!==null).length}/{profile.companies.length} company names registered.</p><div className="tt-table"><table><thead><tr><th>Slot</th><th>Company</th><th>Cash</th><th>Level</th></tr></thead><tbody>{profile.companies.map(c=><tr key={c.id}><td>{c.slot}</td><td>{c.name??"Not registered"}</td><td>{formatMoney(c.cash_paise)}</td><td>{c.level}</td></tr>)}</tbody></table></div></section> :
      company && <><div className="tt-stat-grid"><article><span>Available cash</span><strong>{formatMoney(company.cash_paise)}</strong></article><article><span>Company level</span><strong>{company.level}</strong></article><article><span>Employees</span><strong>{profile.workforce.reduce((n,w)=>n+w.employee_count,0)}</strong></article></div><section className="tt-panel"><h2>Your workforce</h2>{profile.workforce.map(w=><div className="tt-check" key={w.department}><span>{w.department}</span><strong>{w.employee_count}</strong></div>)}</section></>)}
    {(admin || company?.name!==null) && <PermissionCheck client={client} profile={profile}/>}
  </div>;
}
function AccountApp({client}:{client:SupabaseClient}) {
  const [session,setSession]=useState<Session|null|undefined>(undefined);
  const [access,setAccess]=useState<Access|null>(null);
  const [attempt,setAttempt]=useState(0);
  const [route,setRoute]=useState(()=>parseRoute(window.location.hash));
  const [logoutBusy,setLogoutBusy]=useState(false);
  const [logoutError,setLogoutError]=useState("");
  const userId=session?.user.id;
  useEffect(()=>{
    const {data:{subscription}}=client.auth.onAuthStateChange((_event,next)=>{
      // Synchronous callback only; authenticated requests run separately in effects.
      setSession(next);
    });
    return ()=>subscription.unsubscribe();
  },[client]);
  useEffect(()=>{
    const update=()=>setRoute(parseRoute(window.location.hash));
    window.addEventListener("hashchange",update);
    return ()=>window.removeEventListener("hashchange",update);
  },[]);
  useEffect(()=>{
    if (!userId) {setAccess(null);return;}
    const controller=new AbortController();
    let active=true;
    setAccess({userId,state:"loading"});
    const timeout=window.setTimeout(()=>{
      if(active){setAccess({userId,state:"error",message:"Account verification timed out. Check your network."});controller.abort();}
    },15000);
    void loadProfile(client,userId,controller.signal).then(profile=>{
      if(active&&!controller.signal.aborted) setAccess({userId,state:"ready",profile});
    }).catch((error:unknown)=>{
      if(active&&!controller.signal.aborted) setAccess({userId,state:error instanceof UnassignedAccount?"denied":"error",
        message:error instanceof UnassignedAccount?error.message:"Unable to verify account access. Check your network and try again."});
    }).finally(()=>window.clearTimeout(timeout));
    return ()=>{active=false;controller.abort();window.clearTimeout(timeout);};
  },[client,userId,attempt]);
  // Never render a prior account while the new account is being checked.
  const ready=access?.userId===userId && access?.state==="ready"?access.profile:null;
  useEffect(()=>{
    if(session===null && route!=="login") window.location.hash="#/login";
    if(ready && !canOpen(route,ready.membership.role)) window.location.hash=routeFor(ready.membership.role);
  },[session,ready,route]);
  useEffect(()=>{
    if(!ready)return;
    const current=ready.competition;
    let active=true;let busy=false;
    const controller=new AbortController();
    const check=async()=>{
      if(!active || busy)return;
      busy=true;
      try {
        const result=await client.from("tt_sessions").select("id,status")
          .order("created_at",{ascending:false}).order("id",{ascending:false}).limit(1).abortSignal(controller.signal);
        const newest=result.data?.[0];
        if(active && !result.error && newest && (newest.id!==current.id || newest.status!==current.status))
          setAttempt(n=>n+1);
      }catch{ /* Network recovery: try on next poll or manual refresh. */ }
      finally{busy=false;}
    };
    const timer=window.setInterval(()=>void check(),12000);
    const focus=()=>void check();
    window.addEventListener("focus",focus);
    return ()=>{active=false;controller.abort();window.clearInterval(timer);window.removeEventListener("focus",focus);};
  },[client,ready]);
  async function logout() {
    if(logoutBusy) return;
    setLogoutBusy(true);setLogoutError("");
    try {
      const {error}=await client.auth.signOut({scope:"local"});
      // Even if server refresh-token revocation fails, SDK local scope clears local session.
      if(error) setLogoutError("Sign-out request reported an error. Please retry if this screen remains.");
    } catch {setLogoutError("Unable to sign out. Check your connection and try again.");}
    finally {setLogoutBusy(false);}
  }
  if(session===undefined) return <section className="tt-panel tt-center" role="status">Checking your login…</section>;
  if(session===null) return <Login client={client}/>;
  if(logoutBusy) return <section className="tt-panel tt-center" role="status">Signing out…</section>;
  if(!access || access.userId!==userId || access.state==="loading") return <section className="tt-panel tt-center" role="status"><p>Verifying account access…</p><button className="tt-secondary" type="button" onClick={()=>void logout()}>Sign out</button></section>;
  if(access.state==="denied" || access.state==="error") return <section className="tt-panel tt-center"><h2>{access.state==="denied"?"Access not assigned":"Connection problem"}</h2><p role="alert">{access.message}</p>{logoutError&&<p className="tt-error">{logoutError}</p>}<div className="tt-actions"><button className="tt-secondary" type="button" onClick={()=>setAttempt(n=>n+1)}>Retry</button><button className="tt-secondary" type="button" onClick={()=>void logout()}>Sign out</button></div></section>;
  if(!ready || !canOpen(route,ready.membership.role)) return <section className="tt-panel tt-center" role="status">Opening your authorized page…</section>;
  return <WaitingRoom key={ready.userId+":"+ready.competition.id} client={client} profile={ready} onLogout={()=>void logout()}
    onReload={()=>setAttempt(n=>n+1)} logoutBusy={logoutBusy} logoutError={logoutError}/>;
}
export default function App() {
  return <main className="tt-app"><Header/>{supabase?<AccountApp client={supabase}/>:<section className="tt-panel tt-center"><h2>Configuration required</h2><p>Contact the organizer to configure the Supabase environment variables.</p></section>}<footer>Microsoft Campus Club · Gyan Mitra 2027</footer></main>;
}
