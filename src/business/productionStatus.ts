import type { EngineCompany,EngineSnapshot,Level,Line } from "../engine/model";
export function productionCapacity(staff:number,lines:number){
  return Math.min(lines,staff<=0?0:Math.max(1,Math.floor(staff*2/5)));
}
export function staffForLines(lines:number){return lines<=0?0:lines===1?1:Math.ceil(lines*5/2);}
export function productionStatus(line:Line,s:EngineSnapshot,c:EngineCompany,level:Level):string{
  if(!line.enabled)return "No active batch";
  if(s.status==="waiting")return "Waiting for competition start.";
  if(s.status==="paused")return "Competition paused.";
  if(s.status==="finished"||s.status==="results_published"||s.elapsed>=(s.durationSeconds??5400))return "Competition ended.";
  if(s.upgrades?.some(u=>u.kind==="machine"&&u.line===line.line))return "Waiting for machine upgrade to complete.";
  if(c.arrears>0)return "Unpaid operating bills prevent new batches.";
  if(!line.product)return "Select a product and apply settings.";
  const lines=s.lines??[],inventory=s.inventory??[];
  const product=s.products?.find(p=>p.id===line.product);
  if(!product||product.unlockLevel>c.level)return "Product is not yet unlocked.";
  const reserved=lines.reduce((n,l)=>n+(l.quantity??0),0);
  const stock=inventory.reduce((n,i)=>n+i.quantity,0);
  const reservedProduct=lines.filter(l=>l.batchProduct===line.product).reduce((n,l)=>n+(l.quantity??0),0);
  if((inventory.find(i=>i.product===line.product)?.quantity??0)+reservedProduct>=line.target)return "Product stock target reached (including batches).";
  if(stock+reserved>=level.warehouse)return "Warehouse full (including reserved batches).";
  const staff=s.workforce?.find(w=>w.department==="production")?.count??0;
  const capacity=productionCapacity(staff,level.lines);
  const enabled=lines.filter(l=>l.enabled).length;
  const busy=lines.filter(l=>l.due!==null).length;
  if(capacity===0)return "No production staff. Hire or reassign employees.";
  if(enabled>capacity&&busy>=capacity){
    const extra=Math.max(0,staffForLines(enabled)-staff);
    return "Workforce capacity: "+capacity+" of "+enabled+" enabled lines. Add "+extra+" production employee"+(extra===1?"":"s")+" to run all enabled lines.";
  }
  const discounted=s.advisorResearch?.some(x=>x.product===line.product&&x.type==="manufacturing_optimization");
  if(c.cash===0||(!discounted&&c.cash<product.cost))return "Insufficient cash for manufacturing materials.";
  if(s.elapsed+Math.ceil(product.duration/30)*30>(s.durationSeconds??5400))return "Not enough time for a new batch before game end.";
  return "Waiting for the next eligible production tick (30s).";
}
