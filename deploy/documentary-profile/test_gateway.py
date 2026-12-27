from unittest import TestCase,main
from unittest.mock import patch
import http.client,io,json,threading,wave
import gateway

def pcm():
    f=io.BytesIO()
    with wave.open(f,"wb") as w:w.setparams((1,2,16000,0,"NONE",""));w.writeframes(b"\x01\x00"*16000)
    return f.getvalue()

class TestGateway(TestCase):
    @classmethod
    def setUpClass(cls):
        cls.server=gateway.ThreadingHTTPServer(("127.0.0.1",0),gateway.Gateway)
        cls.server.key="fixture-key";cls.thread=threading.Thread(target=cls.server.serve_forever,daemon=True);cls.thread.start()
    @classmethod
    def tearDownClass(cls):
        cls.server.shutdown();cls.server.server_close()
    def call(self,method,path,data=None,key="fixture-key"):
        c=http.client.HTTPConnection("127.0.0.1",self.server.server_port,timeout=3)
        body=json.dumps(data).encode() if data is not None else None
        c.request(method,path,body,{"Authorization":"Bearer "+key,"Content-Type":"application/json"})
        r=c.getresponse();status,headers,raw=r.status,dict(r.getheaders()),r.read();c.close()
        return status,headers,raw
    def test_profile(self):
        with patch.object(gateway,"ready",return_value=True),patch.object(gateway,"render",return_value=pcm()) as f:
            status,headers,_=self.call("POST","/api/gpt-sovits",{"voice_profile":"sagi_documentary","text":"足球","speed":1})
            self.assertEqual(status,200);self.assertEqual(headers["X-SAGI-Voice-Profile"],"sagi_documentary");f.assert_called_once_with("足球",1)
    def test_authentication(self):
        with patch.object(gateway,"render") as f:
            self.assertEqual(self.call("POST","/api/gpt-sovits",{"voice_profile":"sagi_documentary","text":"足球"},key="wrong")[0],401);f.assert_not_called()
    def test_not_ready(self):
        with patch.object(gateway,"ready",return_value=False),patch.object(gateway,"render") as f:
            self.assertEqual(self.call("POST","/api/gpt-sovits",{"voice_profile":"sagi_documentary","text":"足球"})[0],503);f.assert_not_called()
    def test_unknown(self):
        self.assertEqual(self.call("POST","/api/gpt-sovits",{"voice_profile":"other","text":"足球"})[0],400)
    def test_old_route(self):
        with patch.object(gateway,"request_local",return_value=(200,{"Content-Type":"audio/wav"},pcm())) as old:
            status,headers,_=self.call("POST","/api/gpt-sovits",{"text":"旧声线"})
            self.assertEqual(status,200);self.assertNotIn("X-SAGI-Voice-Profile",headers);self.assertEqual(old.call_args.args[0],16468)
    def test_status(self):
        with patch.object(gateway,"request_local",return_value=(200,{"Content-Type":"application/json"},b'{"ok":true,"gpt_sovits_configured":true}')),patch.object(gateway,"ready",return_value=True):
            status,_,body=self.call("GET","/api/engine-status");self.assertEqual(status,200);d=json.loads(body);self.assertTrue(d["gpt_sovits_configured"]);self.assertTrue(d["voice_profiles"][0]["ready"])
    def test_wav(self):self.assertTrue(gateway.wav_valid(pcm()));self.assertFalse(gateway.wav_valid(b"bad response"))
if __name__=="__main__":main()
