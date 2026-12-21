import { cityLots, iso, HEADQUARTERS_HEIGHT, OWN_LOT, scaleFor, CITY_CENTER_Y } from "./model";
import type { Camera, Level, Lot, Point } from "./model";
type G=CanvasRenderingContext2D;
const lots=cityLots();
const colors=[
  ["#d4e2df","#9eb9be","#728f9d"],["#e9dbbc","#c4b49b","#928e87"],
  ["#cbd4e8","#a1b6d1","#708aa7"],["#ded6d1","#b9a7a5","#967e83"],
  ["#d1dfda","#9ab8ab","#6e9b96"]
];
function poly(g:G,p:Point[],fill:string,stroke?:string){
  g.beginPath();g.moveTo(p[0].x,p[0].y);for(const v of p.slice(1))g.lineTo(v.x,v.y);
  g.closePath();g.fillStyle=fill;g.fill();
  if(stroke){g.strokeStyle=stroke;g.lineWidth=.85;g.stroke();}
}
function tile(g:G,x:number,y:number,w:number,d:number,z:number,color:string,stroke?:string){
  poly(g,[iso(x,y,z),iso(x+w,y,z),iso(x+w,y+d,z),iso(x,y+d,z)],color,stroke);
}
function prism(g:G,x:number,y:number,w:number,d:number,h:number,c:string[],z=0){
  const a=iso(x,y,z+h),b=iso(x+w,y,z+h),cc=iso(x+w,y+d,z+h),e=iso(x,y+d,z+h);
  poly(g,[b,iso(x+w,y,z),iso(x+w,y+d,z),cc],c[2],"#31485935");
  poly(g,[e,cc,iso(x+w,y+d,z),iso(x,y+d,z)],c[1],"#31485935");
  poly(g,[a,b,cc,e],c[0],"#effcf435");
}
function path(g:G,a:Point,b:Point,color:string,width=1){
  g.beginPath();g.moveTo(a.x,a.y);g.lineTo(b.x,b.y);g.strokeStyle=color;g.lineWidth=width;g.stroke();
}
function ellipse(g:G,p:Point,rx:number,ry:number,fill:string){
  g.beginPath();g.ellipse(p.x,p.y,rx,ry,0,0,Math.PI*2);g.fillStyle=fill;g.fill();
}
function tree(g:G,x:number,y:number,size=1){
  const base=iso(x,y);ellipse(g,{x:base.x+5,y:base.y+2},12*size,5*size,"#183e3935");
  path(g,iso(x,y,0),iso(x,y,14*size),"#775e47",3*size);
  const p=iso(x,y,18*size);
  ellipse(g,{x:p.x+2,y:p.y+1},10*size,13*size,"#337f6b");
  ellipse(g,{x:p.x-3,y:p.y-4},8*size,10*size,"#73b68a");
  ellipse(g,{x:p.x-4,y:p.y-8},4*size,5*size,"#9bcca0");
}
function windows(g:G,x:number,y:number,w:number,d:number,h:number,own:boolean){
  const floors=Math.max(1,Math.floor((h-8)/17));
  for(let f=0;f<floors;f++){
    const z=8+f*17;
    for(let j=0;j<4;j++){
      const a=x+.16+j*(w-.28)/4,b=a+(w-.28)/4*.72;
      const light=(j+f)%4===0;
      poly(g,[iso(a,y+d,z),iso(b,y+d,z),iso(b,y+d,z+10),iso(a,y+d,z+10)],
        own?(light?"#b1ede0":"#377e86"):(light?"#c9e6dc":"#7297a6"));
      const c=y+.16+j*(d-.28)/4,e=c+(d-.28)/4*.72;
      poly(g,[iso(x+w,c,z),iso(x+w,e,z),iso(x+w,e,z+10),iso(x+w,c,z+10)],
        own?(light?"#8ad2d0":"#225a67"):(light?"#a8c2ca":"#4f7187"));
    }
  }
}
function drawTerrain(g:G){
  prism(g,0,0,17,17,15,["#839e8e","#577e74","#456b68"],-15);
  tile(g,0,0,17,17,0,"#779b85");
  for(let x=0;x<17;x++)for(let y=0;y<17;y++){
    if(x%4===0||y%4===0)tile(g,x,y,1,1,.3,"#435b68");
  }
  // Road edges, lane markings, and crosswalks.
  for(let k=0;k<17;k+=4){
    for(let n=0;n<17;n++){
      if(n%4!==0){
        path(g,iso(k+.5,n+.18,1),iso(k+.5,n+.66,1),"#e2d7a7",1.2);
        path(g,iso(n+.18,k+.5,1),iso(n+.66,k+.5,1),"#e2d7a7",1.2);
      }
    }
    for(let j=0;j<17;j+=4){
      if(k<16&&j<16)for(let s=0;s<4;s++){
        tile(g,k+.08+s*.22,j+.88,.12,.12,1,"#c1d5d3");
        tile(g,k+.88,j+.08+s*.22,.12,.12,1,"#c1d5d3");
      }
    }
  }
  for(const l of lots){
    tile(g,l.x,l.y,3,3,1,"#d3d9c5","#a8bdad");
    tile(g,l.x+.13,l.y+.13,2.74,2.74,1.2,l.kind==="own"?"#99cdb5":l.kind==="park"?"#7bb98c":"#a8b9a2");
    if(l.kind==="own"){
      tile(g,l.x+.22,l.y+.22,2.56,2.56,1.5,"#80c5a9","#e7ffe6");
      const p=[iso(l.x+.11,l.y+.11,2),iso(l.x+2.89,l.y+.11,2),iso(l.x+2.89,l.y+2.89,2),iso(l.x+.11,l.y+2.89,2)];
      for(let i=0;i<4;i++)path(g,p[i],p[(i+1)%4],"#b8ffe1",3);
    }
  }
}
function lotBuilding(g:G,l:Lot,level:Level){
  if(l.kind==="park"){
    tile(g,l.x+.3,l.y+1.33,2.4,.32,2,"#e1d8bd");
    tile(g,l.x+1.33,l.y+.3,.32,2.4,2,"#e1d8bd");
    for(const [a,b] of [[.5,.5],[2.45,.5],[.5,2.45],[2.45,2.45]])tree(g,l.x+a,l.y+b,1.14);
    const p=iso(l.x+1.5,l.y+1.5,2);
    ellipse(g,p,24,12,"#8aacab");ellipse(g,p,18,8,"#53adb9");ellipse(g,{x:p.x-2,y:p.y-1},12,4,"#a1e4df");
    return;
  }
  const own=l.kind==="own";
  const x=l.x+.42,y=l.y+.42,w=2.15,d=2.15;
  const h=own?HEADQUARTERS_HEIGHT[level]:38+l.style*11;
  const palette=own?["#dcf9ec","#75b4a9","#34727d"]:colors[l.style];
  tile(g,x+.18,y+.18,w,d,2,"#39595455");
  prism(g,x,y,w,d,h,palette);
  windows(g,x,y,w,d,h,own);
  // Recessed entrance, awning, roof trim and mechanical equipment.
  poly(g,[iso(x+.8,y+d,0),iso(x+1.35,y+d,0),iso(x+1.35,y+d,15),iso(x+.8,y+d,15)],own?"#174c57":"#49616a");
  prism(g,x+.72,y+d-.04,.72,.25,3,["#e5f6ed","#a6c6bf","#749b9e"],16);
  if(own){
    prism(g,x-.04,y-.04,w+.08,d+.08,3,["#dff9ec","#92cfc2","#5c9e99"],h-3);
    if(level>=2){
      tile(g,x+.23,y+.25,w-.46,d-.5,h+.2,"#4f919c");
      for(let i=0;i<3;i++)tile(g,x+.36+i*.46,y+.48,.33,.65,h+.5,"#3a718d","#9bc3cf");
    }
    if(level===3){
      prism(g,x+.9,y+.85,.68,.68,12,["#e6fff3","#91d2c2","#458b92"],h);
      path(g,iso(x+1.24,y+1.19,h+12),iso(x+1.24,y+1.19,h+32),"#e2f5ef",2);
      ellipse(g,iso(x+1.24,y+1.19,h+32),3,3,"#ffd384");
    }
  }else{
    prism(g,x+.22,y+.24,.66,.47,8,["#d9e4e0","#a3b5b3","#7e989c"],h);
    if(l.style%2===0)tile(g,x+1.02,y+.3,.75,.8,h+.3,"#65889e","#97b5bd");
  }
  tree(g,l.x+.23,l.y+2.76,.76);
  tree(g,l.x+2.75,l.y+.28,.82);
  if(own){
    const p=iso(x+1.07,y+1.07,h+12+(level===3?33:0));
    const label="YOUR COMPANY";
    g.font="bold 12px system-ui";
    g.textAlign="center";
    const width=g.measureText(label).width+24;
    g.fillStyle="#143c39";g.beginPath();g.roundRect(p.x-width/2,p.y-19,width,23,6);g.fill();
    g.fillStyle="#d8ffed";g.fillText(label,p.x,p.y-3);
    poly(g,[{x:p.x-5,y:p.y+4},{x:p.x+5,y:p.y+4},{x:p.x,y:p.y+10}],"#143c39");
  }
}
type Car={x:number;y:number;horizontal:boolean;paint:string};
function traffic(seconds:number):Car[]{
  return Array.from({length:8},(_,i)=>{
    const horizontal=i%2===0;
    const n=((seconds*(.36+i*.035)+i*2.43)%16.6)+.2;
    const lane=[.26,4.72,8.25,12.72][Math.floor(i/2)];
    return {x:horizontal?n:lane,y:horizontal?lane:n,horizontal,paint:["#df9a62","#a5d4ec","#e9ddd1","#7fc7ad"][i%4]};
  });
}
function car(g:G,c:Car){
  const x=c.x,y=c.y,w=c.horizontal ? .55 : .28,d=c.horizontal ? .28 : .55;
  tile(g,x-.04,y-.04,w+.1,d+.1,1,"#182f4255");
  prism(g,x,y,w,d,7,[c.paint,"#8d9ca2","#526e7e"],1);
  prism(g,x+w*.22,y+d*.22,w*.55,d*.55,4,["#d8ecef","#6a96a8","#446777"],8);
}
export function drawCity(g:G,w:number,h:number,dpr:number,camera:Camera,level:Level,t:number){
  g.setTransform(dpr,0,0,dpr,0,0);
  const bg=g.createLinearGradient(0,0,w,h);bg.addColorStop(0,"#e0ede6");bg.addColorStop(1,"#a0c2c0");
  g.fillStyle=bg;g.fillRect(0,0,w,h);
  const s=scaleFor(w,h)*camera.zoom;
  g.translate(w/2+camera.x,h/2+camera.y-CITY_CENTER_Y*s);g.scale(s,s);
  tile(g,.6,.6,17,17,-22,"#315c5c29");
  drawTerrain(g);
  const drawables=[...lots.map(l=>({depth:l.x+l.y+3,draw:()=>lotBuilding(g,l,level)})),
    ...traffic(t).map(c=>({depth:c.x+c.y+.4,draw:()=>car(g,c)}))];
  drawables.sort((a,b)=>a.depth-b.depth).forEach(d=>d.draw());
  // Restore to CSS pixel coordinates on each call, never accumulate transforms.
  g.setTransform(dpr,0,0,dpr,0,0);
}
