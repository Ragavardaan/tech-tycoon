import type { EngineCompany,EngineSnapshot } from "../engine/model";
export type Insight={title:string;detail:string};

export function companyInsights(s:EngineSnapshot,c:EngineCompany):Insight[]{
  if(!s.lines||!s.workforce||!s.inventory||!s.levels||!s.rules||!s.workstations)return [];
  const level=s.levels.find(l=>l.level===c.level);
  if(!level)return [];
  const staff=(department:string)=>s.workforce!.find(w=>w.department===department)?.count??0;
  const station=(department:string)=>s.workstations!.find(w=>w.department===department)?.level??1;
  const production=staff("production"),sales=staff("sales"),operations=staff("operations");
  const total=production+sales+operations;
  const salary=total*s.rules.salary;
  const enabled=s.lines.filter(l=>l.enabled);
  const busy=s.lines.filter(l=>l.due!==null).length;
  const committed=s.inventory.reduce((n,i)=>n+i.quantity,0)+s.lines.reduce((n,l)=>n+(l.quantity??0),0);
  const fill=level.warehouse>0?committed/level.warehouse:0;
  const capacity=Math.min(level.lines,production===0?0:Math.max(1,Math.floor(production*2/5)));
  const suggestions:Insight[]=[];
  const add=(title:string,detail:string)=>suggestions.push({title,detail});
  if(s.status==="waiting")return [
    {title:"Prepare your opening",detail:"When the competition starts, select products and stock targets, then enable your production lines."},
    {title:"Plan for balanced growth",detail:"Keep a cash reserve for salaries, operating costs and materials; compare pricing options with expected demand."}
  ];
  if(s.status==="finished"||s.status==="results_published")return [{title:"Competition complete",detail:"Review your final profit, satisfaction and efficiency. No further business changes are available."}];
  if(c.arrears>0)add("Unpaid operating bills","Clear outstanding bills before investing. New manufacturing and upgrades may be blocked while arrears remain.");
  else if(c.cash<2*salary)add("Protect your cash reserve","Available cash is below two monthly salary bills (before overhead and materials). Avoid large optional purchases until cash recovers.");
  if(sales===0)add("No sales staff","No sales can be fulfilled without sales employees. Reassign or hire staff when business actions are available.");
  if(production===0)add("No production staff","Your factory cannot start new batches without production employees. Reassign or hire production staff.");
  if(enabled.length>capacity)add("Production staffing bottleneck",production+" production employees support "+capacity+" concurrent lines, but "+enabled.length+" are enabled. Increase production staffing or reduce active lines.");
  if(fill>=.8)add("Warehouse nearly full",Math.round(fill*100)+"% of warehouse capacity is committed, including unfinished batches. Review stock targets and sales pricing before producing more.");
  if(enabled.length===0&&fill<.8&&production>0)add("Production is stopped","No line is enabled. Start a product with an affordable stock target to create inventory for sales.");
  if(fill>=.45&&sales*(100+20*(station("sales")-1))<300&&sales>0)add("Sales capacity may be limiting fulfillment","Your current sales staffing and workstation level provide less than base sales capacity. Consider increasing sales staff or upgrading the sales workstation.");
  if(fill<.15&&enabled.length>0&&sales>0&&s.processedTick>0)add("Monitor stock availability","Only "+Math.round(fill*100)+"% of warehouse capacity is committed. If products keep selling out, check stock targets and production batch capacity.");
  if(c.satisfaction<65)add("Improve customer satisfaction","Satisfaction is "+c.satisfaction+"%. Maintain stock to fulfill demand; review operations staffing and workstation level to support service.");
  if(c.profit<0&&s.processedTick>=10)add("Review operating losses","Cumulative profit is negative. Compare product margins, pricing and operating bills before expanding.");
  if(s.processedTick>=10&&c.efficiency<6500)add("Efficiency needs attention","Cumulative efficiency is "+(c.efficiency/100).toFixed(1)+"%. Check how many machines run and whether available stock fulfills customer demand.");
  if(suggestions.length<3&&enabled.length>0&&fill<.8)add("Review production and sales balance",busy+" of "+level.lines+" production lines currently have batches. Monitor finished stock and demand before buying more equipment.");
  if(suggestions.length<3&&operations*(100+20*(station("operations")-1))<300)add("Operations could support service","Your current operations staffing/workstation is below the service-support threshold. Consider a balanced staffing allocation or upgrade when affordable.");
  if(suggestions.length<3&&total<level.employeeLimit)add("Unused employee capacity",total+" of "+level.employeeLimit+" employee slots are filled. Hire only where production, sales or service is constrained; every employee adds salary.");
  if(suggestions.length<3)add("Keep your cash and growth balanced","Compare profit and available cash before optional spending. Keep room for wages, operating expenses and new production batches.");
  return suggestions.slice(0,3);
}
