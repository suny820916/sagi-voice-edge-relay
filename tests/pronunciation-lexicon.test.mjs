import test from 'node:test';
import assert from 'node:assert/strict';
import {normalizeLexicon,applyLexicon,addLexiconEntry,removeLexiconEntry} from '../free-mobile/pronunciation-lexicon.mjs';

test('pronunciation lexicon prefers longer exact terms and preserves original when unmatched',()=>{
  const entries=normalizeLexicon([
    {term:'中国队',reading:'中国国家队'},
    {term:'中国',reading:'中华'},
    {term:'TORANHE',reading:'托朗戈'},
  ]);
  const source='中国队参加TORANHE杯，中国球迷来了。';
  const out=applyLexicon(source,entries);
  assert.equal(out.text,'中国国家队参加托朗戈杯，中华球迷来了。');
  assert.deepEqual(out.applied.map(x=>[x.term,x.count]),[['TORANHE',1],['中国队',1],['中国',1]]);
});

test('lexicon add replaces duplicate term and remove is exact',()=>{
  let entries=addLexiconEntry([], 'vMix', '维米克斯');
  entries=addLexiconEntry(entries, 'vMix', '维密克斯');
  assert.equal(entries.length,1);
  assert.equal(entries[0].reading,'维密克斯');
  entries=removeLexiconEntry(entries,'vMix');
  assert.equal(entries.length,0);
});
