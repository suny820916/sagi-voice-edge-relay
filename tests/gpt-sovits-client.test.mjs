import test from 'node:test';
import assert from 'node:assert/strict';
import {buildGptSoVitsRequest,gptSoVitsConfigured,synthesizeGptSoVits} from '../gpt-sovits-client.js';

test('GPT-SoVITS config requires endpoint and reference voice',()=>{
  assert.equal(gptSoVitsConfigured({GPT_SOVITS_URL:'https://tts.example'}),false);
  assert.equal(gptSoVitsConfigured({GPT_SOVITS_URL:'https://tts.example',GPT_SOVITS_REF_AUDIO_PATH:'/voices/sagi.wav'}),true);
});

test('director style can select dedicated reference audio',()=>{
  const req=buildGptSoVitsRequest({text:'球进了！',style:'football_goal',speed:1.12},{
    GPT_SOVITS_REF_AUDIO_PATH:'/voices/base.wav',
    GPT_SOVITS_REF_AUDIO_GOAL:'/voices/goal.wav',
    GPT_SOVITS_PROMPT_TEXT:'普通解说',
    GPT_SOVITS_PROMPT_TEXT_GOAL:'进球时刻'
  });
  assert.equal(req.ref_audio_path,'/voices/goal.wav');
  assert.equal(req.prompt_text,'进球时刻');
  assert.equal(req.text_lang,'zh');
  assert.equal(req.media_type,'wav');
  assert.equal(req.speed_factor,1.12);
});

test('client calls official /tts JSON endpoint and returns audio',async()=>{
  let seen;
  const fetcher=async(url,init)=>{
    seen={url,body:JSON.parse(init.body),headers:init.headers};
    return new Response(new Uint8Array(2048),{status:200,headers:{'content-type':'audio/wav'}});
  };
  const out=await synthesizeGptSoVits({text:'塔城队进球了',style:'football_pro',speed:.95},{
    GPT_SOVITS_URL:'https://voice.example/',
    GPT_SOVITS_REF_AUDIO_PATH:'/voices/sagi.wav',
    GPT_SOVITS_PROMPT_LANG:'zh',
    GPT_SOVITS_PROMPT_TEXT:'萨吉体育解说',
    GPT_SOVITS_TOKEN:'secret'
  },fetcher);
  assert.equal(seen.url,'https://voice.example/tts');
  assert.equal(seen.body.ref_audio_path,'/voices/sagi.wav');
  assert.equal(seen.body.text,'塔城队进球了');
  assert.equal(seen.headers.Authorization,'Bearer secret');
  assert.equal(out.route,'gpt-sovits');
  assert.equal(out.audio.byteLength,2048);
});
