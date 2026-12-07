const clamp=(n,min,max)=>Math.max(min,Math.min(max,n));

function envText(env,key,fallback=""){
  const value=String(env?.[key]??"").trim();
  return value||fallback;
}

function voiceProfile(style,env){
  const suffix=style==="football_goal"?"GOAL":style==="football_warm"?"WARM":"PRO";
  const ref=envText(env,`GPT_SOVITS_REF_AUDIO_${suffix}`,envText(env,"GPT_SOVITS_REF_AUDIO_PATH"));
  const prompt=envText(env,`GPT_SOVITS_PROMPT_TEXT_${suffix}`,envText(env,"GPT_SOVITS_PROMPT_TEXT"));
  return {ref,prompt};
}

export function gptSoVitsConfigured(env){
  return Boolean(envText(env,"GPT_SOVITS_URL")&&envText(env,"GPT_SOVITS_REF_AUDIO_PATH"));
}

export function buildGptSoVitsRequest(payload,env){
  const {ref,prompt}=voiceProfile(String(payload?.style||"football_pro"),env);
  if(!ref)throw new Error("GPT_SOVITS_REFERENCE_NOT_CONFIGURED");
  return {
    text:String(payload?.text||"").trim(),
    text_lang:envText(env,"GPT_SOVITS_TEXT_LANG","zh"),
    ref_audio_path:ref,
    aux_ref_audio_paths:[],
    prompt_text:prompt,
    prompt_lang:envText(env,"GPT_SOVITS_PROMPT_LANG","zh"),
    top_k:15,
    top_p:1,
    temperature:1,
    text_split_method:envText(env,"GPT_SOVITS_SPLIT_METHOD","cut5"),
    batch_size:1,
    split_bucket:true,
    speed_factor:clamp(Number(payload?.speed||1),0.7,1.35),
    fragment_interval:0.3,
    seed:-1,
    media_type:"wav",
    streaming_mode:false,
    parallel_infer:true,
    repetition_penalty:1.35
  };
}

export async function synthesizeGptSoVits(payload,env,fetcher=fetch){
  const base=envText(env,"GPT_SOVITS_URL").replace(/\/+$/,"");
  if(!base)throw new Error("GPT_SOVITS_URL_NOT_CONFIGURED");
  const body=buildGptSoVitsRequest(payload,env);
  if(!body.text)throw new Error("GPT_SOVITS_TEXT_REQUIRED");
  const headers={"Content-Type":"application/json"};
  const token=envText(env,"GPT_SOVITS_TOKEN");
  if(token)headers.Authorization=`Bearer ${token}`;
  const controller=new AbortController();
  const timeout=Math.max(5000,Math.min(180000,Number(env?.GPT_SOVITS_TIMEOUT_MS||120000)));
  const timer=setTimeout(()=>controller.abort("timeout"),timeout);
  let response;
  try{
    response=await fetcher(base+"/tts",{method:"POST",headers,body:JSON.stringify(body),signal:controller.signal});
  }catch(err){
    if(controller.signal.aborted)throw new Error("GPT_SOVITS_TIMEOUT");
    throw err;
  }finally{
    clearTimeout(timer);
  }
  if(!response.ok){
    const detail=await response.text().catch(()=>"");
    throw new Error(`GPT_SOVITS_HTTP_${response.status}:${detail.slice(0,180)}`);
  }
  const audio=await response.arrayBuffer();
  if(audio.byteLength<512)throw new Error("GPT_SOVITS_EMPTY_AUDIO");
  const contentType=response.headers.get("content-type")||"audio/wav";
  return {
    audio,
    provider:"GPT-SoVITS",
    model:envText(env,"GPT_SOVITS_MODEL","GPT-SoVITS"),
    quality:"gpt-sovits",
    route:"gpt-sovits",
    contentType,
    performance_style:String(payload?.style||"football_pro"),
    tempo:Number(body.speed_factor.toFixed(3))
  };
}
