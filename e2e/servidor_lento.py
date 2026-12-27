# Servidor HTTP con velocidad limitada (como una conexión real) para el E2E.
# A velocidad local sin límite, la red virtual del emulador se saturaba.
# QA-17/QA-12: soporta Range (206 + Content-Range) para probar la
# reanudación real del actualizador, igual que el CDN de GitHub.
import http.server, sys, time, os, re
LIM = 4 * 1024 * 1024  # 4 MB/s

class H(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        ruta = self.translate_path(self.path)
        if not os.path.isfile(ruta):
            self.send_error(404)
            return
        tamano = os.path.getsize(ruta)
        inicio, fin, codigo = 0, tamano - 1, 200
        rango = self.headers.get("Range")
        if rango:
            m = re.match(r"bytes=(\d+)-(\d*)$", rango.strip())
            if not m or int(m.group(1)) >= tamano:
                self.send_response(416)
                self.send_header("Content-Range", f"bytes */{tamano}")
                self.end_headers()
                return
            inicio = int(m.group(1))
            if m.group(2):
                fin = min(int(m.group(2)), tamano - 1)
            codigo = 206
        self.send_response(codigo)
        self.send_header("Content-Type", "application/octet-stream")
        self.send_header("Accept-Ranges", "bytes")
        self.send_header("Content-Length", str(fin - inicio + 1))
        if codigo == 206:
            self.send_header("Content-Range", f"bytes {inicio}-{fin}/{tamano}")
        self.end_headers()
        with open(ruta, "rb") as f:
            f.seek(inicio)
            quedan = fin - inicio + 1
            while quedan > 0:
                b = f.read(min(256 * 1024, quedan))
                if not b:
                    break
                try:
                    self.wfile.write(b)
                except (BrokenPipeError, ConnectionResetError):
                    return
                quedan -= len(b)
                time.sleep(len(b) / LIM)

    def log_message(self, *a):
        pass

os.chdir(sys.argv[2])
http.server.ThreadingHTTPServer(("0.0.0.0", int(sys.argv[1])), H).serve_forever()
