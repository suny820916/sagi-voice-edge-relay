"""Optional local GPT profile gateway. Does not modify the existing Bridge or SSH."""
from pathlib import Path
import argparse, getpass, hashlib, hmac, http.client, io, json, os, socket, threading, wave
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlsplit

HERE=Path(__file__).resolve().parent
PROFILE="sagi_documentary"
REF=HERE/"sagi_documentary_reference.wav"
PROMPT=HERE/"reference.txt"
PROOF=HERE/"route-test.json"
OUTPUT=HERE/"SAGI_纪录片男声_本机试听.wav"
MAX_BODY=16*1024*1024
MAX_AUDIO=64*1024*1024
LOCK=threading.Lock()
ORIGIN="https://voice.sagisports.cn"
TEST_TEXT="足球启蒙的第一步，是让每一个孩子都愿意走进球场。"

def reference_digest():
    return hashlib.sha256(REF.read_bytes()+b"\0"+PROMPT.read_bytes()).hexdigest()

def wav_valid(raw):
    try:
        with wave.open(io.BytesIO(raw),"rb") as w:
            return w.getframerate()>0 and .2<=w.getnframes()/w.getframerate()<=600 and len(w.readframes(min(100,w.getnframes())))>0
    except (wave.Error,EOFError): return False

def read_response(r,max_bytes=MAX_AUDIO):
    data=r.read(max_bytes+1)
    if len(data)>max_bytes: raise RuntimeError("上游响应超过限制")
    return data

def request_local(port,method,path,headers=None,body=None,timeout=105):
    c=http.client.HTTPConnection("127.0.0.1",port,timeout=timeout)
    try:
        c.request(method,path,body=body,headers=headers or {})
        r=c.getresponse()
        return r.status,dict(r.getheaders()),read_response(r)
    finally:c.close()

def build_request(text,speed=1):
    if not REF.is_file() or not PROMPT.is_file(): raise RuntimeError("缺少参考音色或参考文本")
    prompt=PROMPT.read_text(encoding="utf-8").strip()
    if not prompt: raise RuntimeError("参考文本为空")
    if not isinstance(text,str) or not 0<len(text.strip())<=600: raise ValueError("输入1至600字")
    try:speed=float(speed)
    except (TypeError,ValueError):speed=1
    if not .7<=speed<=1.35:speed=1
    return {"text":text.strip(),"text_lang":"zh","ref_audio_path":str(REF.resolve()),"aux_ref_audio_paths":[],
       "prompt_text":prompt,"prompt_lang":"zh","top_k":15,"top_p":1,"temperature":1,
       "text_split_method":"cut5","batch_size":1,"split_bucket":True,"speed_factor":speed,
       "fragment_interval":.3,"seed":-1,"media_type":"wav","streaming_mode":False,
       "parallel_infer":True,"repetition_penalty":1.35}

def render(text,speed=1):
    req=build_request(text,speed)
    status,headers,raw=request_local(9880,"POST","/tts",{"Content-Type":"application/json"},json.dumps(req,ensure_ascii=False).encode())
    if status!=200 or not wav_valid(raw): raise RuntimeError("本地 GPT-SoVITS 未返回有效 WAV（HTTP "+str(status)+"）")
    return raw

def ready():
    try:
        if json.loads(PROOF.read_text(encoding="utf-8")).get("reference_sha256")!=reference_digest():return False
        with socket.create_connection(("127.0.0.1",9880),timeout=.3):return True
    except (OSError,ValueError,KeyError):return False

def selftest():
    print("正在使用原有本地 GPT-SoVITS 9880 渲染试听，不改变原模型或现有桥接。",flush=True)
    if not REF.is_file() or not wav_valid(REF.read_bytes()):raise RuntimeError("参考 WAV 无效")
    with LOCK:raw=render(TEST_TEXT)
    OUTPUT.write_bytes(raw)
    PROOF.write_text(json.dumps({"reference_sha256":reference_digest(),"route":"local /tts","check":"valid WAV only; no acoustic quality verdict"}),encoding="utf-8")
    print("技术连通测试通过，试听生成文件："+str(OUTPUT),flush=True)

class Gateway(BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def allowed(self):
        # Only this existing mobile endpoint or a same-origin/no-Origin local API client.
        if self.headers.get("Origin","") not in ("",ORIGIN):return False
        return hmac.compare_digest(self.headers.get("Authorization","").encode(),("Bearer "+self.server.key).encode())
    def reply(self,status,raw,headers=None):
        self.send_response(status)
        for k,v in (headers or {}).items():
            if k.lower() not in ("content-length","connection","transfer-encoding","server","date","keep-alive","proxy-authenticate","proxy-authorization"):
                self.send_header(k,v)
        self.send_header("Content-Length",str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)
    def json_reply(self,status,data):
        self.reply(status,json.dumps(data,ensure_ascii=False).encode(),{"Content-Type":"application/json; charset=utf-8","Cache-Control":"no-store"})
    def body(self):
        try:n=int(self.headers.get("Content-Length","0"))
        except ValueError:raise ValueError("Invalid length")
        if not 0<=n<=MAX_BODY or self.headers.get("Transfer-Encoding"):raise ValueError("请求超出限制")
        return self.rfile.read(n)
    def proxy(self,body=None):
        # Exact existing local Bridge, never arbitrary destination or client-supplied path as host.
        parsed=urlsplit(self.path)
        if parsed.scheme or parsed.netloc or not self.path.startswith("/") or self.path.startswith("//"):
            return self.json_reply(400,{"ok":False,"error":"Invalid path"})
        hdr={k:v for k,v in self.headers.items() if k.lower() not in ("host","connection","transfer-encoding","content-length","proxy-authorization","proxy-connection")}
        try:status,headers,raw=request_local(16468,self.command,self.path,hdr,body)
        except (OSError,http.client.HTTPException,RuntimeError):
            return self.json_reply(502,{"ok":False,"error":"原 GPT Bridge 未响应"})
        if self.command=="GET" and parsed.path=="/api/engine-status" and status==200 and self.allowed():
            try:
                data=json.loads(raw)
                if isinstance(data,dict) and data.get("ok",True):
                    profiles=[p for p in (data.get("voice_profiles") or []) if isinstance(p,dict) and p.get("id")!=PROFILE]
                    profiles.append({"id":PROFILE,"name":"SAGI 纪录片男声","ready":ready()})
                    data["voice_profiles"]=profiles
                    return self.json_reply(200,data)
            except (ValueError,TypeError):pass
        self.reply(status,raw,headers)
    def do_GET(self):self.proxy()
    def do_OPTIONS(self):self.proxy()
    def do_POST(self):
        try:raw=self.body()
        except ValueError as e:return self.json_reply(413,{"ok":False,"error":str(e)})
        if urlsplit(self.path).path!="/api/gpt-sovits":return self.proxy(raw)
        try:d=json.loads(raw)
        except (ValueError,UnicodeError):return self.proxy(raw)
        if not isinstance(d,dict) or "voice_profile" not in d:return self.proxy(raw)
        if d["voice_profile"]!=PROFILE:return self.json_reply(400,{"ok":False,"error":"Unsupported voice profile"})
        if not self.allowed():return self.json_reply(401,{"ok":False,"error":"请在本机设置同一个 Bridge 访问码"})
        if not ready():return self.json_reply(503,{"ok":False,"error":"专属参考音色还未通过本地连通测试"})
        if not LOCK.acquire(blocking=False):return self.json_reply(429,{"ok":False,"error":"专属声线正在生成"})
        try:
            audio=render(d.get("text"),d.get("speed",1))
            return self.reply(200,audio,{"Content-Type":"audio/wav","X-SAGI-Voice-Profile":PROFILE,
                "Access-Control-Expose-Headers":"X-SAGI-Voice-Profile","Cache-Control":"no-store"})
        except (ValueError,RuntimeError,OSError,http.client.HTTPException) as e:
            return self.json_reply(502,{"ok":False,"error":str(e)[:300]})
        finally:LOCK.release()

def main():
    p=argparse.ArgumentParser();p.add_argument("--selftest",action="store_true");p.add_argument("--serve",action="store_true");a=p.parse_args()
    if a.selftest:selftest()
    if not a.serve:return
    if not ready():raise SystemExit("请先完成本地 --selftest，原 Bridge 未改变。")
    # Prompt locally rather than asking to share the existing code in chat.
    key=os.environ.get("SAGI_DOCUMENTARY_BRIDGE_KEY") or getpass.getpass("请输入现有 GPT Bridge 访问码（本地，不显示、不写入文件）：")
    if not key.strip():raise SystemExit("未提供访问码，停止。")
    server=ThreadingHTTPServer(("127.0.0.1",16469),Gateway);server.key=key.strip()
    print("专属声线旁路在 127.0.0.1:16469；原 Bridge 16468 不变。",flush=True);server.serve_forever()
if __name__=="__main__":main()
