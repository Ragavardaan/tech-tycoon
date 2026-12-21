import { describe,expect,it } from "vitest";
import { cityLots,OWN_LOT,HEADQUARTERS_HEIGHT,levelOf,iso,unproject,screen,world,zoomAt,focusCamera,hitsHeadquarters,ownCompany } from "./model";
import type { EngineCompany } from "../engine/model";
describe("local city geometry",()=>{
  it("builds one own lot, 14 anonymous offices and a park with unique coordinates",()=>{
    const lots=cityLots();
    expect(lots).toHaveLength(16);
    expect(new Set(lots.map(l=>l.x+":"+l.y)).size).toBe(16);
    expect(lots.filter(l=>l.kind==="own")).toHaveLength(1);
    expect(lots.filter(l=>l.kind==="office")).toHaveLength(14);
    expect(lots.filter(l=>l.kind==="park")).toHaveLength(1);
    expect(cityLots()).toEqual(lots);
    expect(lots.find(l=>l.kind==="own")).toMatchObject(OWN_LOT);
  });
  it("round trips isometric and screen coordinates",()=>{
    const p=unproject(iso(9.3,4.8));
    expect(p.x).toBeCloseTo(9.3);expect(p.y).toBeCloseTo(4.8);
    const c={zoom:1.65,x:35,y:-80},v=iso(12,5,80);
    const r=world(screen(v,c,1000,500),c,1000,500);
    expect(r.x).toBeCloseTo(v.x);expect(r.y).toBeCloseTo(v.y);
  });
  it("anchors zoom without changing the point under the anchor",()=>{
    const c={zoom:1,x:0,y:0},anchor={x:450,y:280};
    const before=world(anchor,c,1000,500);
    const after=world(anchor,zoomAt(c,1.5,anchor,1000,500),1000,500);
    expect(after.x).toBeCloseTo(before.x);expect(after.y).toBeCloseTo(before.y);
    expect(zoomAt(c,100,anchor,1000,500).zoom).toBe(3);
  });
  it("detects the HQ roof for all three completed levels; excludes far-away points",()=>{
    for(const level of [1,2,3] as const){
      expect(hitsHeadquarters(iso(OWN_LOT.x+1.35,OWN_LOT.y+1.35,HEADQUARTERS_HEIGHT[level]),level)).toBe(true);
      expect(hitsHeadquarters(iso(0,0),level)).toBe(false);
      const c=focusCamera(1000,500,level);expect(c.zoom).toBeGreaterThan(1);
    }
    expect(HEADQUARTERS_HEIGHT[3]).toBeGreaterThan(HEADQUARTERS_HEIGHT[2]);
    expect(HEADQUARTERS_HEIGHT[2]).toBeGreaterThan(HEADQUARTERS_HEIGHT[1]);
    expect(levelOf(9)).toBe(1);
  });
  it("selects only the exact membership company; never falls back to another company",()=>{
    const base={slot:1,name:"Demo",cash:100,profit:0,revenue:0,expenses:0,arrears:0,satisfaction:70,efficiency:0,level:1};
    const a:EngineCompany={...base,id:"a"},b:EngineCompany={...base,id:"b"};
    expect(ownCompany([a,b],"b")).toEqual(b);
    expect(ownCompany([a,b],"missing")).toBeUndefined();
    expect(ownCompany([a,b],null)).toBeUndefined();
  });
});
