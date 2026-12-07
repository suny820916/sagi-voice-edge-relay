function monoSamples(buffer){
  const channels=Array.from({length:buffer.numberOfChannels},(_,i)=>buffer.getChannelData(i));
  const mono=new Float32Array(buffer.length);
  for(let i=0;i<buffer.length;i++){
    let sum=0;
    for(const channel of channels)sum+=channel[i];
    mono[i]=sum/channels.length;
  }
  return mono;
}

export function findSpeechBounds(samples,sampleRate,{headPadMs=80,tailPadMs=120}={}){
  if(!samples?.length)return {start:0,end:0,threshold:0};
  let peak=0;
  for(const sample of samples)peak=Math.max(peak,Math.abs(sample));
  if(peak<0.002)return {start:0,end:samples.length,threshold:0};
  const threshold=Math.max(0.0025,peak*.018);
  const window=Math.max(1,Math.round(sampleRate*.012));
  const active=index=>{
    let sum=0,count=0;
    for(let i=index;i<Math.min(samples.length,index+window);i++){sum+=samples[i]*samples[i];count++}
    return count&&Math.sqrt(sum/count)>=threshold;
  };
  let first=0,last=samples.length;
  for(let i=0;i<samples.length;i+=window){if(active(i)){first=i;break}}
  for(let i=Math.max(0,samples.length-window);i>=0;i-=window){if(active(i)){last=Math.min(samples.length,i+window);break}}
  const head=Math.round(sampleRate*headPadMs/1000),tail=Math.round(sampleRate*tailPadMs/1000);
  return {start:Math.max(0,first-head),end:Math.min(samples.length,last+tail),threshold};
}

export function normalizationGain(samples,targetPeak=.89){
  let peak=0;
  for(const sample of samples||[])peak=Math.max(peak,Math.abs(sample));
  if(peak<.001)return 1;
  return Math.max(.70,Math.min(1.60,targetPeak/peak));
}

function wavFromChannels(channels,sampleRate,start,end,gain){
  const count=Math.max(0,end-start),channelCount=channels.length;
  const bytesPerFrame=channelCount*2;
  const buffer=new ArrayBuffer(44+count*bytesPerFrame),view=new DataView(buffer);
  const tag=(offset,value)=>[...value].forEach((ch,i)=>view.setUint8(offset+i,ch.charCodeAt(0)));
  tag(0,'RIFF');view.setUint32(4,buffer.byteLength-8,true);tag(8,'WAVE');tag(12,'fmt ');
  view.setUint32(16,16,true);view.setUint16(20,1,true);view.setUint16(22,channelCount,true);
  view.setUint32(24,sampleRate,true);view.setUint32(28,sampleRate*bytesPerFrame,true);
  view.setUint16(32,bytesPerFrame,true);view.setUint16(34,16,true);tag(36,'data');
  view.setUint32(40,count*bytesPerFrame,true);
  let offset=44;
  for(let i=start;i<end;i++)for(const channel of channels){
    const sample=Math.max(-1,Math.min(1,channel[i]*gain));
    view.setInt16(offset,Math.round(sample*(sample<0?32768:32767)),true);offset+=2;
  }
  return new Blob([buffer],{type:'audio/wav'});
}

export function waveformPeaks(samples,bins=84){
  if(!samples?.length)return new Array(bins).fill(0);
  const out=[];
  for(let b=0;b<bins;b++){
    const start=Math.floor(samples.length*b/bins),end=Math.max(start+1,Math.floor(samples.length*(b+1)/bins));
    let peak=0;
    for(let i=start;i<Math.min(samples.length,end);i++)peak=Math.max(peak,Math.abs(samples[i]));
    out.push(peak);
  }
  const max=Math.max(.0001,...out);
  return out.map(value=>value/max);
}

export async function polishAudio(blob,{trim=true,normalize=true,bins=84}={}){
  const AC=globalThis.AudioContext||globalThis.webkitAudioContext;
  if(!AC||!blob)return {audio:blob,durationSeconds:0,trimmedMs:0,gainDb:0,peaks:[]};
  const ctx=new AC();
  try{
    const decoded=await ctx.decodeAudioData(await blob.arrayBuffer());
    const mono=monoSamples(decoded);
    const bounds=trim?findSpeechBounds(mono,decoded.sampleRate):{start:0,end:decoded.length};
    const gain=normalize?normalizationGain(mono.subarray(bounds.start,bounds.end)):1;
    const channels=Array.from({length:decoded.numberOfChannels},(_,i)=>decoded.getChannelData(i));
    const audio=wavFromChannels(channels,decoded.sampleRate,bounds.start,bounds.end,gain);
    const trimmed=Math.max(0,decoded.length-(bounds.end-bounds.start));
    return {
      audio,
      durationSeconds:(bounds.end-bounds.start)/decoded.sampleRate,
      trimmedMs:trimmed/decoded.sampleRate*1000,
      gainDb:20*Math.log10(gain),
      peaks:waveformPeaks(mono.subarray(bounds.start,bounds.end),bins),
    };
  }finally{await ctx.close().catch(()=>{})}
}

export async function analyzeWaveform(blob,bins=84){
  const AC=globalThis.AudioContext||globalThis.webkitAudioContext;
  if(!AC||!blob)return [];
  const ctx=new AC();
  try{
    const decoded=await ctx.decodeAudioData(await blob.arrayBuffer());
    return waveformPeaks(monoSamples(decoded),bins);
  }finally{await ctx.close().catch(()=>{})}
}
