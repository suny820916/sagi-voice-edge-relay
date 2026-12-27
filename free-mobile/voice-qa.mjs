// V1.9 mobile QA. Independent transcription, never supply source text to ASR.
export const QA_ORIGIN="https://sagi-voice-edge-relay.sg3544225.workers.dev";
const MAX=15*1024*1024;
const DIGITS="零一二三四五六七八九";
function numberText(s){
 if(s.length>=4||s[0]==="0")return [...s].map(x=>DIGITS[+x]).join("");
 let n=+s;if(n<10)return DIGITS[n];
 if(n<20)return "十"+(n%10?DIGITS[n%10]:"");
 if(n<100)return DIGITS[Math.floor(n/10)]+"十"+(n%10?DIGITS[n%10]:"");
 return DIGITS[Math.floor(n/100)]+"百"+(n%100<10&&n%100?"零":"")+(n%100?numberText(String(n%100)):"")
}
export function normalizeQA(s){
 return String(s??"").normalize("NFKC").toLowerCase()
   .replace(/(\d+)\s*%/g,"百分之$1")
   .replace(/(\d+)\s*[:：]\s*(\d+)/g,"$1比$2")
   .replace(/(\d+)\s*[—–-]\s*(\d+)/g,"$1到$2")
   .replace(/[0-9]+/g,numberText).replace(/[^\p{L}\p{N}]/gu,"");
}
export function compareQA(reference,segments,parts=[]){
 const expected=[...normalizeQA(reference)];if(!expected.length||expected.length>1500)throw Error("原稿为空或超长");
 const transcript=[],heard=[],timing=[];
 for(const seg of segments??[]){
  const txt=String(seg.text??"").trim();if(!txt)continue;
  const a=Number(seg.start),b=Number(seg.end);
  if(!Number.isFinite(a)||!Number.isFinite(b)||a<0||b<a)throw Error("识别时间轴无效");
  transcript.push(txt);for(const c of normalizeQA(txt)){heard.push(c);timing.push({start:a,end:b})}
 }
 if(!heard.length)return {status:"review",match:null,transcript:"",issues:[{type:"empty",expected:reference,heard:"",start:0,end:null,reason:"未识别出有效语音，不能判定通过"}]};
 if(heard.length>3000)throw Error("识别文本超出质检范围");
 const n=expected.length,m=heard.length,cols=m+1,dp=new Uint16Array((n+1)*cols);
 for(let i=0;i<=n;i++)dp[i*cols]=i;
 for(let j=0;j<=m;j++)dp[j]=j;
 for(let i=1;i<=n;i++)for(let j=1;j<=m;j++)dp[i*cols+j]=Math.min(dp[(i-1)*cols+j]+1,dp[i*cols+j-1]+1,dp[(i-1)*cols+j-1]+(expected[i-1]===heard[j-1]?0:1));
 let i=n,j=m,ops=[];
 while(i||j){
  let v=dp[i*cols+j];
  if(i&&j&&v===dp[(i-1)*cols+j-1]+(expected[i-1]===heard[j-1]?0:1)){
   ops.push({type:expected[i-1]===heard[j-1]?"equal":"replace",i:i-1,j:j-1});i--;j--;
  }else if(i&&v===dp[(i-1)*cols+j]+1){ops.push({type:"delete",i:i-1,j});i--}
  else {ops.push({type:"insert",i,j:j-1});j--}
 }
 ops.reverse();
 // Parts are mapped only when their normalized spoken strings fully reconstruct the snapshot.
 const partTexts=parts.map(normalizeQA);const mapped=partTexts.join("")===expected.join("");
 const partRanges=[];let p=0;
 if(mapped)partTexts.forEach((t,index)=>{const len=[...t].length;partRanges.push({index,start:p,end:p+len});p+=len});
 const issues=[];let group=[];
 function finish(){
  if(!group.length)return;
  const exp=group.filter(o=>o.type!=="insert"),obs=group.filter(o=>o.type!=="delete");
  const expectedText=exp.map(o=>expected[o.i]).join(""),heardText=obs.map(o=>heard[o.j]).join("");
  const lo=group[0].j,hi=group.at(-1).j;
  const before=timing[Math.max(0,lo-1)],after=timing[Math.min(m-1,hi)];
  let start=obs.length?timing[obs[0].j].start:before?.start??0;
  let end=obs.length?timing[obs.at(-1).j].end:after?.end??before?.end??start;
  const idx=exp.length?exp[0].i:group[0].i,last=exp.length?exp.at(-1).i+1:idx;
  let overlaps=partRanges.filter(r=>last>idx?r.start<last&&r.end>idx:r.start<idx&&r.end>idx);
  const partIndex=overlaps.length===1?overlaps[0].index:null;
  let type=exp.length&&obs.length?"replace":exp.length?"delete":"insert";
  issues.push({type,expected:expectedText,heard:heardText,start:Math.max(0,start),end:Math.max(start,end),context:expected.slice(Math.max(0,idx-7),Math.min(n,last+7)).join(""),partIndex,
   reason:{replace:"疑似错读或识别器误识别",delete:"疑似漏读或未识别",insert:"疑似多读或误识别"}[type]});group=[]
 }
 for(const o of ops){if(o.type==="equal")finish();else group.push(o)}finish();
 return {status:issues.length?"review":"text_match",match:Math.max(0,Math.round((1-dp[n*cols+m]/Math.max(n,m))*1000)/10),transcript:transcript.join(" "),issues}
}
let token="";
async function activate(fetcher,signal){
 const r=await fetcher(QA_ORIGIN+"/api/activate",{method:"POST",headers:{"Content-Type":"application/json"},body:"{}",cache:"no-store",signal});
 const d=await r.json().catch(()=>({}));
 if(!r.ok||!d.ok||!d.token)throw Error("质检服务尚未连接（"+r.status+"）");
 token=d.token;
}
export async function transcribeQA(blob,{fetcher=fetch,signal}={}){
 if(!blob||blob.size<44)throw Error("音频为空");
 if(blob.size>MAX)throw Error("音频超过15 MB，请导入压缩配音。");
 if(!token)await activate(fetcher,signal);
 async function once(){
  const form=new FormData();form.append("audio",blob,"sagi_qa_audio");form.append("language","zh");
  return fetcher(QA_ORIGIN+"/api/caption",{method:"POST",headers:{Authorization:"Bearer "+token},body:form,cache:"no-store",signal});
 }
 let r=await once();if(r.status===401){token="";await activate(fetcher,signal);r=await once()}
 const data=await r.json().catch(()=>({}));
 if(!r.ok||!data.ok||!Array.isArray(data.segments))throw Error(r.status===429?"质检服务繁忙，稍后重试": "识别失败（"+r.status+"）");
 return data;
}
