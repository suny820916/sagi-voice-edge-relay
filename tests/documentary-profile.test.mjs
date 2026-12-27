import test from "node:test";import assert from "node:assert/strict";
import {makeProviders} from "../free-mobile/free-provider-adapters.mjs";
const audio=new Uint8Array(2048);
test("documentary is separate and requests fixed profile",async()=>{
 let requested;
 const p=makeProviders(async(url,init)=>{requested={url,body:JSON.parse(init.body)};return new Response(audio,{headers:{"Content-Type":"audio/wav","X-SAGI-Voice-Profile":"sagi_documentary"}})});
 const doc=p.find(x=>x.engine==="sagi_documentary");
 const out=await doc.generate({text:"为身边的足球加油",mode:"ai_female",style:"football_warm",profile:{speed:.94}});
 assert.ok(requested.url.endsWith("/api/gpt-sovits"));assert.equal(requested.body.voice_profile,"sagi_documentary");
 assert.equal(requested.body.mode,"ai_male");assert.equal(requested.body.speed,.94);assert.equal(out.voiceProfile,"sagi_documentary");
 assert.ok(p.find(x=>x.engine==="edge"));assert.ok(p.find(x=>x.engine==="gpt_sovits"));
});
test("no silent fallback when response lacks exact profile",async()=>{
 const p=makeProviders(async()=>new Response(audio,{headers:{"Content-Type":"audio/wav"}})).find(x=>x.engine==="sagi_documentary");
 await assert.rejects(()=>p.generate({text:"测试"}),/未经后端确认/);
});
test("backend unavailable rejects",async()=>{
 const p=makeProviders(async()=>new Response("offline",{status:503})).find(x=>x.engine==="sagi_documentary");
 await assert.rejects(()=>p.generate({text:"测试"}),/HTTP 503/);
});
