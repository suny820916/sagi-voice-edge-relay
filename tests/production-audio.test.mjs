import test from 'node:test';
import assert from 'node:assert/strict';
import {findSpeechBounds,normalizationGain,waveformPeaks} from '../free-mobile/production-audio.mjs';

test('speech bounds trim long outer silence while preserving padding',()=>{
  const rate=1000;
  const samples=new Float32Array(2000);
  for(let i=500;i<1500;i++)samples[i]=.3*Math.sin(i*.2);
  const {start,end}=findSpeechBounds(samples,rate,{headPadMs:80,tailPadMs:120});
  assert.ok(start<=500&&start>=380,start);
  assert.ok(end>=1500&&end<=1640,end);
});

test('normalization gain is bounded and waveform is normalized',()=>{
  const samples=Float32Array.from([0,.1,-.25,.5,-.2,.05]);
  const gain=normalizationGain(samples,.89);
  assert.ok(gain>1&&gain<=1.6);
  const peaks=waveformPeaks(samples,3);
  assert.equal(peaks.length,3);
  assert.equal(Math.max(...peaks),1);
});
