import type { SupabaseClient } from "@supabase/supabase-js";
import { chooseSession } from "./model";
import type { Company, GameSession, Membership, Profile, Workforce } from "./model";

export class UnassignedAccount extends Error {}

export async function loadProfile(client: SupabaseClient, userId: string, signal: AbortSignal): Promise<Profile> {
  // Verify identity against Auth; all database access also uses the signed-in user's JWT and RLS.
  const { data: authData, error: authError } = await client.auth.getUser();
  if (authError || authData.user?.id !== userId) throw new Error("Unable to verify the current login.");
  if (signal.aborted) throw new Error("Cancelled");
  const members = await client.from("tt_memberships")
    .select("session_id,user_id,role,company_id").eq("user_id",userId).abortSignal(signal);
  if (members.error) throw new Error("Could not retrieve account assignment.");
  const memberships = (members.data ?? []) as Membership[];
  if (!memberships.length) throw new UnassignedAccount("Your account is not assigned to a competition.");
  const games = await client.from("tt_sessions").select("id,name,status,created_at")
    .in("id",memberships.map(m=>m.session_id)).abortSignal(signal);
  if (games.error) throw new Error("Could not retrieve competition.");
  const competition = chooseSession((games.data ?? []) as GameSession[]);
  if (!competition) throw new UnassignedAccount("No assigned competition is available.");
  const membership = memberships.find(m=>m.session_id===competition.id);
  if (!membership || (membership.role!=="admin" && membership.role!=="team") ||
      (membership.role==="team" && !membership.company_id) ||
      (membership.role==="admin" && membership.company_id!==null)) throw new UnassignedAccount("Invalid account assignment.");
  // Scope normal queries explicitly, in addition to RLS.
  let cq = client.from("tt_companies").select("id,slot,name,level,cash_paise,satisfaction").eq("session_id",competition.id);
  if (membership.role==="team") cq=cq.eq("id",membership.company_id!);
  const cr=await cq.order("slot").abortSignal(signal);
  if (cr.error) throw new Error("Could not retrieve authorized company data.");
  const companies=(cr.data ?? []) as Company[];
  let workforce: Workforce[]=[];
  if (membership.role==="team") {
    if (companies.length!==1 || companies[0].id!==membership.company_id) throw new UnassignedAccount("Company assignment could not be verified.");
    const wr=await client.from("tt_workforce").select("department,employee_count")
      .eq("session_id",competition.id).eq("company_id",membership.company_id!).abortSignal(signal);
    if (wr.error) throw new Error("Could not retrieve workforce.");
    workforce=(wr.data ?? []) as Workforce[];
  }
  return {userId,membership,competition,companies,workforce};
}
export type PermissionReport = { label: string; passed: boolean }[];
// Non-mutating verification using the actual browser JWT. Run only in the development waiting room.
export async function verifyPermissions(client: SupabaseClient, profile: Profile): Promise<PermissionReport> {
  const s=profile.competition.id;
  const admin=profile.membership.role==="admin";
  const c=profile.membership.company_id;
  const queries=await Promise.all([
    client.from("tt_companies").select("id").eq("session_id",s),
    client.from("tt_memberships").select("user_id,company_id,role").eq("session_id",s),
    client.from("tt_inventory").select("company_id").eq("session_id",s),
    client.from("tt_workforce").select("company_id").eq("session_id",s),
    client.from("tt_transactions").select("company_id").eq("session_id",s),
    client.from("tt_results").select("company_id").eq("session_id",s),
    client.from("tt_products").select("id"),
  ]);
  const [companies,members,inventory,workforce,transactions,results,products]=queries;
  const total=companies.data?.length??0;
  const scoped=(r: {error: unknown;data: {company_id: string}[] | null}, perCompany:number) =>
    !r.error && r.data?.length===(admin?total*perCompany:perCompany) && (admin || r.data.every(row=>row.company_id===c));
  return [
    {label:admin?"15–17 authorized companies":"Only my company is readable",passed:!companies.error && (admin?total>=15&&total<=17:total===1) && (admin || companies.data?.[0]?.id===c)},
    {label:admin?"Assigned account mappings":"Only my account mapping is readable",passed:!members.error && members.data?.length===(admin?total+1:1) && (admin || members.data[0].user_id===profile.userId)},
    {label:"Inventory visibility",passed:scoped(inventory,5)},
    {label:"Workforce visibility",passed:scoped(workforce,3)},
    {label:"Financial ledger visibility",passed:scoped(transactions,1)},
    {label:"No actual final results created",passed:!results.error && results.data?.length===0},
    {label:"Shared product catalogue",passed:!products.error && products.data?.length===5},
  ];
}
