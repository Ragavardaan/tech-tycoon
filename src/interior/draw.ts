import { isoInterior as iso,interiorFit,ROOM_INFO,ADVISOR_POSITION } from "./model";
import type { InteriorData,MachineView,Point } from "./model";
type G=CanvasRenderingContext2D;
function polygon(g:G,points:Point[],fill:string,stroke?:string){
  g.beginPath();g.moveTo(points[0].x,points[0].y);
  for(const p of points.slice(1))g.lineTo(p.x,p.y);
  g.closePath();g.fillStyle=fill;g.fill();
  if(stroke){g.strokeStyle=stroke;g.lineWidth=1;g.stroke();}
}
function plane(g:G,x:number,y:number,w:number,d:number,z:number,fill:string,stroke?:string){
  polygon(g,[iso(x,y,z),iso(x+w,y,z),iso(x+w,y+d,z),iso(x,y+d,z)],fill,stroke);
}
function prism(g:G,x:number,y:number,w:number,d:number,h:number,colors:string[],z=0){
  const a=iso(x,y,z+h),b=iso(x+w,y,z+h),c=iso(x+w,y+d,z+h),e=iso(x,y+d,z+h);
  polygon(g,[b,iso(x+w,y,z),iso(x+w,y+d,z),c],colors[2],"#30454c35");
  polygon(g,[e,c,iso(x+w,y+d,z),iso(x,y+d,z)],colors[1],"#30454c35");
  polygon(g,[a,b,c,e],colors[0],"#fafaf44a");
}
function line(g:G,a:Point,b:Point,color:string,width=1){
  g.beginPath();g.moveTo(a.x,a.y);g.lineTo(b.x,b.y);g.strokeStyle=color;g.lineWidth=width;g.stroke();
}
function oval(g:G,p:Point,rx:number,ry:number,color:string){
  g.beginPath();g.ellipse(p.x,p.y,rx,ry,0,0,Math.PI*2);g.fillStyle=color;g.fill();
}
function text(g:G,p:Point,value:string,color:string,size=11){
  g.font="bold "+size+"px system-ui,sans-serif";g.textAlign="center";g.textBaseline="middle";g.fillStyle=color;g.fillText(value,p.x,p.y);
}
function rounded(g:G,x:number,y:number,w:number,h:number,color:string){
  g.beginPath();g.roundRect(x,y,w,h,4);g.fillStyle=color;g.fill();
}
const metal=["#e4e9df","#a3b9b6","#718d91"];
const steel=["#93b8bd","#679398","#47747f"];
const wood=["#e5c69b","#caa879","#a07d57"];
const dark=["#55747e","#395764","#294554"];
const teal=["#9ce8c7","#57b79f","#318987"];
const gold=["#f5d79b","#d6ac68","#b68a4e"];
function floor(g:G,data:InteriorData){
  prism(g,0,0,13,10,17,["#dbe0d2","#71918c","#496e74"],-17);
  plane(g,0,0,13,10,0,"#d8d8c8");
  const rooms=["#b9d9d6","#ded4bd","#c3d9c7","#dcc7a5"];
  ROOM_INFO.forEach((r,i)=>{
    plane(g,r.x,r.y,r.w,r.d,1,rooms[i],"#7f9a93");
    for(let x=r.x;x<r.x+r.w-.2;x+=1.2)line(g,iso(x,r.y,1.2),iso(x,r.y+r.d,1.2),"#698f862c");
    for(let y=r.y;y<r.y+r.d-.2;y+=1.2)line(g,iso(r.x,y,1.2),iso(r.x+r.w,y,1.2),"#698f862c");
  });
  // Cutaway walls behind the scene, with glass panels in the office wing.
  prism(g,0,0,13,.13,62,["#f3f3e8","#d3dfd6","#8eaaa7"]);
  prism(g,0,.13,.13,9.87,62,["#f3f3e8","#dddcd0","#9cb7b5"]);
  for(let i=0;i<6;i++){
    const x=.35+i*2.05;
    polygon(g,[iso(x,.135,19),iso(x+1.6,.135,19),iso(x+1.6,.135,51),iso(x,.135,51)],"#77a9b9","#bddcdd");
    line(g,iso(x+.8,.14,19),iso(x+.8,.14,51),"#d8efed",2);
  }
  for(let i=0;i<4;i++){
    const y=.55+i*2.2;
    polygon(g,[iso(.14,y,19),iso(.14,y+1.65,19),iso(.14,y+1.65,51),iso(.14,y,51)],"#8cb5bd","#c8e2df");
  }
  // Central walkway and low separators allow all furniture to remain visible.
  line(g,iso(5.9,.4,1),iso(5.9,9.6,1),"#f7f5e3",3);
  for(let i=0;i<5;i++)plane(g,5.78,.7+i*1.8,.21,.55,1.5,"#7fa59e");
  plane(g,.3,4.82,5,.25,1.5,"#a2b8b0");
  plane(g,6.5,6.15,6.2,.25,1.5,"#a2b8b0");
  // Decorative level plaque on the facility floor; no extra state.
  text(g,iso(5.9,9.5,2),"HQ • L"+data.level,"#41665f",13);
}
// Small original, block-built toy people drawn with the same isometric geometry as the factory.
// All roles reuse this renderer; no downloaded character meshes, sprites or simulation state.
type WorkerRole="sales"|"operations"|"production"|"advisor";
const uniforms:Record<WorkerRole,{shirt:string[];pants:string[];badge:string}>={
  sales:{shirt:["#a0e4cf","#51a89b","#347f79"],pants:["#637d85","#3b5866","#293f50"],badge:"#f6e7ad"},
  operations:{shirt:["#b5d0ed","#648ab8","#436b9a"],pants:["#6d7e92","#42566b","#2d4256"],badge:"#ecf5ee"},
  production:{shirt:["#ffe2a3","#d59c54","#b17a42"],pants:["#637b8a","#425b70","#304658"],badge:"#fff1d5"},
  advisor:{shirt:["#ad9add","#7655aa","#533e81"],pants:["#5e7890","#3a5165","#293c51"],badge:"#ffda8c"}
};
const workerSkin=[
  ["#f8d7b4","#dfaa82","#c58a65"],
  ["#e8b98c","#c48a5e","#a96e49"],
  ["#c8936d","#a36b4e","#85513d"],
  ["#f6c8a0","#d69c79","#b98160"]
];
const workerHair=[
  ["#765349","#4b3532","#302325"],
  ["#514843","#302d2b","#201f22"],
  ["#a37249","#705030","#513821"]
];
const workerShoes=["#526371","#334756","#283844"];
const hardhat=["#ffe299","#efbf58","#ca9240"];
function worker(g:G,x:number,y:number,role:WorkerRole,t:number,phase:number){
  const u=uniforms[role];
  const skin=workerSkin[phase%workerSkin.length];
  const hair=workerHair[phase%workerHair.length];
  // The idle sway only moves the arms; boots stay planted and the body remains aligned.
  const sway=Math.sin(t*2+phase)*1.4;
  const p=iso(x,y,0);
  oval(g,{x:p.x+2,y:p.y+2},12,4,"#31444d35");
  // Paired block legs, wider boots, boxy torso and articulated rectangular sleeves.
  const legY=y-.09;
  prism(g,x-.155,legY+.025,.135,.19,3.2,workerShoes);
  prism(g,x+.02,legY+.025,.135,.19,3.2,workerShoes);
  prism(g,x-.145,legY,.125,.17,10.5,u.pants,3);
  prism(g,x+.02,legY,.125,.17,10.5,u.pants,3);
  prism(g,x-.27,y-.085,.10,.17,11.2,u.shirt,14.8+sway);
  prism(g,x-.27,y-.085,.10,.17,3.6,skin,11.2+sway);
  prism(g,x-.16,y-.12,.32,.24,12.8,u.shirt,13.5);
  prism(g,x+.17,y-.085,.10,.17,11.2,u.shirt,14.8-sway);
  prism(g,x+.17,y-.085,.10,.17,3.6,skin,11.2-sway);
  // Neck and cubic head with a simple painted face on the visible front plane.
  prism(g,x-.055,y-.055,.11,.11,2.8,skin,25.8);
  prism(g,x-.185,y-.15,.37,.30,10.8,skin,28);
  const faceY=y+.153;
  for(const ex of [x-.094,x+.073]){
    line(g,iso(ex,faceY,34.7),iso(ex,faceY,32.8),"#332a30",1.65);
  }
  line(g,iso(x-.044,faceY,30.7),iso(x+.045,faceY,30.7),"#844e46",1.2);
  // Each department has distinct clothing details, and the production crew wears work helmets.
  if(role==="production"){
    prism(g,x-.215,y-.18,.43,.36,3.4,hardhat,38);
    prism(g,x-.235,y+.13,.47,.095,1.4,hardhat,38);
  }else{
    prism(g,x-.20,y-.165,.40,.33,3.6,hair,38);
    if(phase%3===0||role==="advisor")prism(g,x-.20,y+.12,.095,.055,4,hair,35.5);
  }
  const frontY=y+.124;
  // Collar, miniature name badge or high-visibility strip.
  line(g,iso(x-.09,frontY,24.5),iso(x,frontY,22), "#eff4e9",1.5);
  line(g,iso(x+.09,frontY,24.5),iso(x,frontY,22), "#eff4e9",1.5);
  if(role==="production"){
    line(g,iso(x-.145,frontY,18.7),iso(x+.145,frontY,18.7),u.badge,1.75);
  } else {
    line(g,iso(x+.07,frontY,21.4),iso(x+.133,frontY,21.4),u.badge,2.4);
  }
}
function plant(g:G,x:number,y:number){
  prism(g,x,y,.35,.35,8,gold);
  const p=iso(x+.17,y+.17,18);oval(g,p,10,14,"#539a78");
  oval(g,{x:p.x-4,y:p.y-6},6,8,"#86c49a");
}
function desk(g:G,x:number,y:number,level:number,kind:"sales"|"operations"){
  prism(g,x+.08,y+.08,.13,.13,17,dark);
  prism(g,x+1.0,y+.72,.13,.13,17,dark);
  prism(g,x,y,1.2,.85,4,wood,17);
  prism(g,x+.3,y+.3,.45,.16,14,level>=2?steel:dark,21);
  plane(g,x+.25,y+.54,.48,.20,22,"#e6e3cf");
  prism(g,x+.83,y+.18,.18,.2,6,teal,21);
  prism(g,x+.40,y+.98,.4,.35,10,kind==="sales"?teal:steel);
  if(level===3)prism(g,x+.8,y+.28,.23,.14,13,steel,21);
}
function machine(g:G,x:number,y:number,m:MachineView,t:number,live:boolean){
  const palette=m.level>=3?teal:m.level===2?steel:metal;
  plane(g,x-.08,y-.08,2.45,1.7,1.5,"#94aaa0");
  prism(g,x,y,2.15,1.4,10,dark);
  prism(g,x+.05,y+.05,1.22,1.3,35,palette,10);
  // Recessed production chamber, screen and output conveyor.
  polygon(g,[iso(x+.2,y+1.36,18),iso(x+1.11,y+1.36,18),iso(x+1.11,y+1.36,37),iso(x+.2,y+1.36,37)],"#355a60","#bdd4cf");
  polygon(g,[iso(x+.34,y+1.365,22),iso(x+.95,y+1.365,22),iso(x+.95,y+1.365,32),iso(x+.34,y+1.365,32)],m.batch?"#86ddb5":"#789598");
  prism(g,x+1.34,y+.18,.75,.98,4,steel,10);
  plane(g,x+1.38,y+.23,.67,.86,14.5,"#455d62");
  for(let n=0;n<5;n++)line(g,iso(x+1.4,y+.25+n*.16,15),iso(x+2.03,y+.25+n*.16,15),"#819a99",1.4);
  if(m.batch){
    const a=live?(t*.4)%1:.36;
    prism(g,x+1.48,y+.25+a*.5,.29,.25,8,gold,15);
  }
  const light=iso(x+.97,y+.2,47);
  oval(g,light,4.8,4.8,m.upgrading?"#ffcd77":m.batch?(live&&Math.sin(t*3)>0)?"#caff8c":"#6cdda0":m.enabled?"#f3cf85":"#7b9090");
  const label=iso(x+1.1,y+.8,60);
  rounded(g,label.x-46,label.y-10,92,19,"#183744");
  text(g,{x:label.x,y:label.y-1},"LINE "+m.line+" · L"+m.level,"#f2fff5",10);
  const bar=iso(x+1.1,y+1.4,11);
  rounded(g,bar.x-37,bar.y+3,74,5,"#324b54");
  if(m.batch&&m.progress>0)rounded(g,bar.x-37,bar.y+3,Math.max(1,74*m.progress),5,"#76e6b0");
  text(g,{x:bar.x,y:bar.y+17},m.upgrading?"UPGRADING":m.batch?Math.ceil(m.remaining??0)+"s":m.enabled?"READY":"STOPPED","#233e3d",9);
}
function boxes(g:G,x:number,y:number,layers:number){
  for(let k=0;k<layers;k++)prism(g,x,y,.67,.63,11,gold,1+k*11);
}
type Item={depth:number;draw:()=>void};
export function renderInterior(g:G,w:number,h:number,dpr:number,data:InteriorData,t:number,live:boolean){
  g.setTransform(dpr,0,0,dpr,0,0);
  const grad=g.createLinearGradient(0,0,w,h);grad.addColorStop(0,"#c6ddd3");grad.addColorStop(1,"#83a8aa");
  g.fillStyle=grad;g.fillRect(0,0,w,h);
  const f=interiorFit(w,h);g.translate(f.x,f.y);g.scale(f.scale,f.scale);
  plane(g,.38,.52,13,10,-22,"#42646133");
  floor(g,data);
  const items:Item[]=[];
  const add=(x:number,y:number,draw:()=>void)=>items.push({depth:x+y,draw});
  const deskCount=(department:"sales"|"operations")=>Math.min(4,Math.max(2,Math.ceil(data.staff[department]/2)));
  for(const department of ["sales","operations"] as const){
    const baseY=department==="sales" ? .65 : 5.7;
    for(let i=0;i<deskCount(department);i++){
      const x=.75+(i%2)*2.35,y=baseY+Math.floor(i/2)*1.75;
      add(x+1,y+1,()=>desk(g,x,y,data.stations[department],department));
    }
    for(let i=0;i<Math.min(data.staff[department],8);i++){
      const x=.65+(i%4)*1.25,y=baseY+1.3+Math.floor(i/4)*1.75;
      add(x,y,()=>worker(g,x,y,department,live?t:0,i));
    }
  }
  data.machines.forEach((m,i)=>{
    const x=6.65+(i%2)*3.0,y=.65+Math.floor(i/2)*2.6;
    add(x+2,y+1.4,()=>machine(g,x,y,m,t,live&&m.batch));
  });
  for(let i=0;i<Math.min(data.staff.production,10);i++){
    const x=6.65+(i%5)*1.16,y=2.6+Math.floor(i/5)*2.55;
    add(x,y,()=>worker(g,x,y,"production",live?t:0,i));
  }
  // Shared production workstation: upgrade changes monitor and cabinet styling.
  add(12.45,5.6,()=>{
    const x=12.0,y=5.0,level=data.stations.production;
    prism(g,x,y,.7,.75,20,level===3?teal:level===2?steel:metal);
    prism(g,x+.14,y+.12,.36,.17,14,dark,20);
    plane(g,x+.10,y+.42,.45,.18,21,"#d3ddd0");
    if(level>=2)prism(g,x+.53,y+.1,.10,.28,12,teal,20);
    if(level===3)prism(g,x+.53,y+.46,.13,.22,9,gold,20);
  });
  // Warehouse racks: visible crate density is illustrative of real total stock, not one crate per unit.
  for(let i=0;i<6;i++){
    const x=6.8+i*.96,y=7.0;
    add(x,y,()=>{prism(g,x,y,.78,.72,5,dark);prism(g,x+.05,y+.05,.06,.06,36,steel);
      prism(g,x+.70,y+.05,.06,.06,36,steel);prism(g,x,y,.78,.72,4,metal,20);
      const layers=data.stock>0?Math.max(0,Math.min(2,Math.ceil(data.stock/Math.max(1,data.capacity)*12)-i*2)):0;
      if(layers)boxes(g,x+.05,y+.04,layers);
      if(layers===2)prism(g,x+.06,y+.05,.62,.62,10,gold,24);
    });
  }
  for(let i=0;i<4;i++){
    const x=7.5+i*1.12,y=8.65;
    if(data.stock>0&&i<Math.min(4,Math.ceil(data.stock/50)))add(x,y,()=>boxes(g,x,y,1));
  }
  add(.35,4.3,()=>plant(g,.35,4.3));add(.35,9.5,()=>plant(g,.35,9.5));
  add(5.2,.4,()=>plant(g,5.2,.4));add(12.35,9.4,()=>plant(g,12.35,9.4));
  // Advisor is a decorative visitor, never a paid employee or a simulation entity.
  const advisor=ADVISOR_POSITION;
  add(advisor.x,advisor.y,()=>{oval(g,iso(advisor.x,advisor.y,1),12,6,"#e7b64a88");
    worker(g,advisor.x,advisor.y,"advisor",live?t:0,2);});
  items.sort((a,b)=>a.depth-b.depth).forEach(i=>i.draw());
  g.setTransform(dpr,0,0,dpr,0,0);
}
