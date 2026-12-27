import test from "node:test";
import assert from "node:assert/strict";
import {compareQA,normalizeQA,transcribeQA} from "../free-mobile/voice-qa.mjs";
const seg=(text,start=1,end=4)=>[{text,start,end}];
test("same text reports text match not phonetic pass",()=>{const r=compareQA("游戏、练习",seg("游戏练习"));assert.equal(r.status,"text_match");assert.equal(r.match,100)});
test("missing",()=>{const r=compareQA("游戏再练习",seg("游戏"));assert.equal(r.issues[0].type,"delete")});
test("extra",()=>{assert.ok(compareQA("游戏练习",seg("游戏游戏练习")).issues.some(x=>x.type==="insert"))});
test("wrong with part map",()=>{const r=compareQA("先游戏再练习",seg("先游戏再联系"),["先游戏","再练习"]);assert.equal(r.issues[0].partIndex,1);assert.equal(r.issues[0].start,1)});
test("no unverified part map",()=>{assert.equal(compareQA("先游戏再练习",seg("先游戏再联系"),["不一致"]).issues[0].partIndex,null)});
test("no speech is not pass",()=>{assert.equal(compareQA("游戏",[]).match,null)});
test("numbers",()=>assert.equal(normalizeQA("4—8岁 20% 2:1"),normalizeQA("四到八岁 百分之二十 二比一")));
test("invalid time",()=>assert.throws(()=>compareQA("游戏",seg("游戏",4,1))));
test("uses real audio, not reference",async()=>{
 const calls=[];const f=async(url,init)=>{calls.push({url,init});return new Response(JSON.stringify(url.endsWith("activate")?{ok:true,token:"fixture"}:{ok:true,segments:seg("游戏")}),{status:200})};
 const d=await transcribeQA(new Blob([new Uint8Array(100)]),{fetcher:f});
 assert.equal(d.segments[0].text,"游戏");assert.equal(calls[1].init.body.get("language"),"zh");
 assert.equal(calls[1].init.body.get("reference"),null);assert.equal(calls[1].init.body.get("audio").size,100);
});
test("false response is not recognized",async()=>{await assert.rejects(()=>transcribeQA(new Blob([new Uint8Array(100)]),{fetcher:async()=>new Response(JSON.stringify({ok:false}),{status:503})}))});
