import html,http.server,sys,os,email.parser,email.policy,re
# Uploads come only from the ChatGPT tab driver.js runs in, and stay under this size.
ORIGIN='https://chatgpt.com'; MAX_BODY=400*1024*1024
os.chdir(os.path.dirname(os.path.abspath(__file__))); os.makedirs('out',exist_ok=True)
class H(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        # Nothing here is for a page on another site, or another name pointed at 127.0.0.1.
        if self.headers.get('Host') not in ('127.0.0.1:8765','localhost:8765'): return self.send_error(403)
        super().do_GET()
    def do_POST(self):
        n=int(self.headers.get('Content-Length') or 0)
        if self.headers.get('Origin')!=ORIGIN or not 0<n<=MAX_BODY: return self.send_error(403)
        body=self.rfile.read(n)
        msg=email.parser.BytesParser(policy=email.policy.HTTP).parsebytes(b'Content-Type: '+self.headers['Content-Type'].encode()+b'\r\n\r\n'+body)
        saved=[]; ret='https://chatgpt.com/'
        for part in msg.iter_parts():
            fn=part.get_filename(); name=part.get_param('name',header='content-disposition')
            if fn:
                fn=re.sub(r'[^A-Za-z0-9._-]','_',os.path.basename(fn)); data=part.get_payload(decode=True)
                open(os.path.join('out',fn),'wb').write(data); saved.append(f'{fn} {len(data)}')
            elif name: saved.append(f'[{name}] '+part.get_content().strip()[:2000])
        open('out/_log.txt','a').write('\n'.join(saved)+'\n')
        self.send_response(200); self.send_header('Content-Type','text/html'); self.end_headers()
        self.wfile.write(('<!doctype html><title>saved</title><pre id=r>SAVED '+str(len(saved))+'\n'+html.escape('\n'.join(saved))+'</pre>').encode())
    def log_message(self,*a): pass
http.server.ThreadingHTTPServer(('127.0.0.1',8765),H).serve_forever()
