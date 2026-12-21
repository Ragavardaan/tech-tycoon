import type { EngineCompany } from "../engine/model";

export type Point = { x:number; y:number };
export type Level = 1|2|3;
export type Lot = { x:number; y:number; kind:"office"|"park"|"own"; style:number };
export const CITY_SIZE=17;
export const OWN_LOT={x:13,y:9};
export const LEVEL_LABELS={1:"Startup",2:"Enterprise",3:"Corporation"} as const;
export const HEADQUARTERS_HEIGHT={1:53,2:100,3:156} as const;
export function levelOf(level:number):Level {
  return level===3?3:level===2?2:1;
}
// The same fictional surroundings appear for every team. No opponent identifiers,
// company statistics or (even inferred) real company levels feed the renderer.
export function cityLots():Lot[]{
  const result:Lot[]=[];
  for(let x=1;x<17;x+=4)for(let y=1;y<17;y+=4){
    result.push({x,y,kind:x===OWN_LOT.x&&y===OWN_LOT.y?"own":x===1&&y===13?"park":"office",
      style:(x*7+y*3+Math.floor(x/4))%5});
  }
  return result;
}
export function ownCompany(companies:EngineCompany[],companyId:string|null):EngineCompany|undefined {
  return companyId?companies.find(c=>c.id===companyId):undefined;
}
export function iso(x:number,y:number,z=0):Point{return {x:(x-y)*36,y:(x+y)*18-z};}
export function unproject(p:Point):Point{return {x:(p.y/18+p.x/36)/2,y:(p.y/18-p.x/36)/2};}
export type Camera={zoom:number;x:number;y:number};
export const DEFAULT_CAMERA:Camera={zoom:1,x:0,y:0};
export const CITY_CENTER_Y=308;
export function scaleFor(w:number,h:number){return Math.max(.1,Math.min(w/1290,h/690));}
export function screen(p:Point,c:Camera,w:number,h:number):Point {
  const s=scaleFor(w,h)*c.zoom;
  return {x:w/2+c.x+p.x*s,y:h/2+c.y+(p.y-CITY_CENTER_Y)*s};
}
export function world(p:Point,c:Camera,w:number,h:number):Point{
  const s=scaleFor(w,h)*c.zoom;
  return {x:(p.x-w/2-c.x)/s,y:(p.y-h/2-c.y)/s+CITY_CENTER_Y};
}
export function clampCamera(c:Camera,w:number,h:number):Camera{
  return {zoom:Math.min(3,Math.max(.8,c.zoom)),x:Math.min(w*.95,Math.max(-w*.95,c.x)),y:Math.min(h*.95,Math.max(-h*.95,c.y))};
}
export function zoomAt(c:Camera,zoom:number,anchor:Point,w:number,h:number):Camera{
  const before=world(anchor,c,w,h);
  const next=clampCamera({...c,zoom},w,h);
  const after=screen(before,next,w,h);
  return clampCamera({...next,x:next.x+anchor.x-after.x,y:next.y+anchor.y-after.y},w,h);
}
export function focusCamera(w:number,h:number,level:Level):Camera{
  const c={zoom:1.85,x:0,y:0};
  const p=screen(iso(OWN_LOT.x+1.5,OWN_LOT.y+1.5,HEADQUARTERS_HEIGHT[level]/2),c,w,h);
  return clampCamera({...c,x:w/2-p.x,y:h/2-p.y},w,h);
}
export function insidePolygon(p:Point,vertices:Point[]):boolean{
  let inside=false;
  for(let i=0,j=vertices.length-1;i<vertices.length;j=i++){
    const a=vertices[i],b=vertices[j];
    if((a.y>p.y)!==(b.y>p.y)&&p.x<(b.x-a.x)*(p.y-a.y)/(b.y-a.y)+a.x)inside=!inside;
  }
  return inside;
}
export function hqFaces(level:Level):Point[][]{
  const x=OWN_LOT.x+.42,y=OWN_LOT.y+.42,w=2.15,d=2.15,h=HEADQUARTERS_HEIGHT[level];
  const a=iso(x,y),b=iso(x+w,y),c=iso(x+w,y+d),e=iso(x,y+d);
  const A=iso(x,y,h),B=iso(x+w,y,h),C=iso(x+w,y+d,h),E=iso(x,y+d,h);
  return [[A,B,C,E],[B,b,c,C],[E,C,c,e],[a,b,c,e]];
}
export function hitsHeadquarters(p:Point,level:Level):boolean {
  return hqFaces(level).some(face=>insidePolygon(p,face));
}
