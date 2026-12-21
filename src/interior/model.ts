import type { Department,EngineCompany,EngineSnapshot,Line,Product } from "../engine/model";
export type ActionSection="production"|"sales"|"workforce"|"workstations"|"finance"|"advisor";
export type RoomId="production"|"sales"|"operations"|"warehouse";
export type Point={x:number;y:number};
export type MachineView={line:number;level:number;enabled:boolean;batch:boolean;progress:number;remaining:number|null;upgrading:boolean;product:string|null;quantity:number|null};
export type InteriorData={level:number;staff:Record<Department,number>;stations:Record<Department,number>;machines:MachineView[];stock:number;committed:number;capacity:number;employeeLimit:number;pendingExpansion:number|null};
export const ADVISOR_POSITION={x:4.65,y:8.6,z:58};
export const ROOM_INFO=[
  {id:"sales",label:"Sales",section:"sales",x:0,y:0,w:5.6,d:4.7,anchor:{x:2.5,y:2.2,z:63}},
  {id:"operations",label:"Operations",section:"workstations",x:0,y:5.3,w:5.6,d:4.7,anchor:{x:2.1,y:7.4,z:48}},
  {id:"production",label:"Production",section:"production",x:6.2,y:0,w:6.8,d:6.0,anchor:{x:9.5,y:2.5,z:75}},
  {id:"warehouse",label:"Warehouse",section:"production",x:6.2,y:6.6,w:6.8,d:3.4,anchor:{x:10.2,y:8.3,z:32}}
] as const;
export const ACTION_LABELS:Record<ActionSection,string>={production:"Manufacturing",sales:"Products & pricing",workforce:"Workforce",workstations:"Department workstations",finance:"Finance & expansion",advisor:"Business advisor"};
export function batchProgress(line:Line,products:Product[],elapsed:number):number{
  if(line.due===null||!line.batchProduct)return 0;
  const product=products.find(p=>p.id===line.batchProduct);
  if(!product||product.duration<=0)return 0;
  const duration=Math.ceil(product.duration/30)*30;
  return Math.max(0,Math.min(1,1-(line.due-elapsed)/duration));
}
export function interiorData(c:EngineCompany,s:EngineSnapshot):InteriorData{
  const staff:Record<Department,number>={production:0,sales:0,operations:0};
  const stations:Record<Department,number>={production:1,sales:1,operations:1};
  for(const row of s.workforce??[])staff[row.department]=row.count;
  for(const row of s.workstations??[])stations[row.department]=row.level;
  const machines=(s.lines??[]).slice().sort((a,b)=>a.line-b.line).map(l=>({
    line:l.line,level:l.machineLevel,enabled:l.enabled,batch:l.due!==null,
    progress:batchProgress(l,s.products??[],s.elapsed),remaining:l.due===null?null:Math.max(0,l.due-s.elapsed),
    upgrading:!!s.upgrades?.some(u=>u.kind==="machine"&&u.line===l.line),
    product:s.products?.find(p=>p.id===(l.batchProduct??l.product))?.name??null,quantity:l.quantity
  }));
  const stock=(s.inventory??[]).reduce((n,i)=>n+i.quantity,0);
  const committed=stock+(s.lines??[]).reduce((n,l)=>n+(l.quantity??0),0);
  const level=s.levels?.find(l=>l.level===c.level);
  return {level:c.level,staff,stations,machines,stock,committed,capacity:level?.warehouse??0,employeeLimit:level?.employeeLimit??0,
    pendingExpansion:s.upgrades?.find(u=>u.kind==="company")?.toLevel??null};
}
// Shared projection for rendered furniture, room labels and pointer floor hit tests.
export function isoInterior(x:number,y:number,z=0):Point{return {x:(x-y)*40,y:(x+y)*20-z};}
export function interiorFit(w:number,h:number){
  const scale=Math.max(.05,Math.min(w/980,h/530));
  return {scale,x:w/2-60*scale,y:h/2-200*scale};
}
export function toScreen(p:Point,w:number,h:number):Point{
  const a=interiorFit(w,h);return {x:a.x+p.x*a.scale,y:a.y+p.y*a.scale};
}
export function floorAt(p:Point,w:number,h:number):Point{
  const a=interiorFit(w,h),x=(p.x-a.x)/a.scale,y=(p.y-a.y)/a.scale;
  return {x:(y/20+x/40)/2,y:(y/20-x/40)/2};
}
export function roomAt(p:Point):ActionSection|null{
  return ROOM_INFO.find(r=>p.x>=r.x&&p.x<=r.x+r.w&&p.y>=r.y&&p.y<=r.y+r.d)?.section??null;
}
