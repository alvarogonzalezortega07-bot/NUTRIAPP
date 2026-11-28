# Servidor HTTP con velocidad limitada (como una conexión real) para el E2E.
# A velocidad local sin límite, la red virtual del emulador se saturaba.
import http.server, sys, time, os
LIM = 4 * 1024 * 1024  # 4 MB/s
class H(http.server.SimpleHTTPRequestHandler):
    def copyfile(self, src, dst):
        while True:
            b = src.read(256 * 1024)
            if not b: break
            dst.write(b); time.sleep(len(b) / LIM)
    def log_message(self, *a): pass
os.chdir(sys.argv[2])
http.server.ThreadingHTTPServer(("0.0.0.0", int(sys.argv[1])), H).serve_forever()
