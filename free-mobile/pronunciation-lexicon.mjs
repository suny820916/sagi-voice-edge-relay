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
  const source=String(text??''),normalized=normalizeLexicon(entries);
  if(!source||!normalized.length)return {text:source,applied:[]};
  const escaped=value=>value.replace(/[|\\{}()[\]^$+*?.-]/g,'\\$&');
  const byTerm=new Map(normalized.map(entry=>[entry.term,entry]));
  const counts=new Map();
  const pattern=new RegExp(normalized.map(entry=>escaped(entry.term)).join('|'),'gu');
  const spoken=source.replace(pattern,term=>{
    counts.set(term,(counts.get(term)||0)+1);
    return byTerm.get(term).reading;
  });
  const applied=normalized.filter(entry=>counts.has(entry.term))
    .map(entry=>({...entry,count:counts.get(entry.term)}));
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
  return normalizeLexicon([{term,reading},...entries.filter(item=>item?.term!==String(term||'').trim())]);
}

export function removeLexiconEntry(entries,term){
  return normalizeLexicon(entries.filter(item=>item.term!==term));
}
