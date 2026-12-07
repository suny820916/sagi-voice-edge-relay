const STORAGE_KEY='sagi-voice-pronunciation-lexicon-v1';

function cleanEntry(entry){
  const term=String(entry?.term||'').trim();
  const reading=String(entry?.reading||'').trim();
  if(!term||!reading||term.length>60||reading.length>80)return null;
  return {term,reading};
}

export function normalizeLexicon(entries=[]){
  const seen=new Set(),out=[];
  for(const raw of entries){
    const entry=cleanEntry(raw);
    if(!entry||seen.has(entry.term))continue;
    seen.add(entry.term);out.push(entry);
    if(out.length>=80)break;
  }
  return out.sort((a,b)=>b.term.length-a.term.length||a.term.localeCompare(b.term,'zh-CN'));
}

export function applyLexicon(text,entries=[]){
  let spoken=String(text??'');
  const applied=[];
  for(const {term,reading} of normalizeLexicon(entries)){
    if(!spoken.includes(term))continue;
    const count=spoken.split(term).length-1;
    spoken=spoken.split(term).join(reading);
    applied.push({term,reading,count});
  }
  return {text:spoken,applied};
}

export function loadLexicon(storage=globalThis.localStorage){
  try{
    const value=JSON.parse(storage?.getItem(STORAGE_KEY)||'[]');
    return normalizeLexicon(Array.isArray(value)?value:[]);
  }catch{return []}
}

export function saveLexicon(entries,storage=globalThis.localStorage){
  const normalized=normalizeLexicon(entries);
  try{storage?.setItem(STORAGE_KEY,JSON.stringify(normalized))}catch{}
  return normalized;
}

export function addLexiconEntry(entries,term,reading){
  const next=normalizeLexicon([{term,reading},...entries.filter(item=>item?.term!==String(term||'').trim())]);
  return next;
}

export function removeLexiconEntry(entries,term){
  return normalizeLexicon(entries.filter(item=>item.term!==term));
}
