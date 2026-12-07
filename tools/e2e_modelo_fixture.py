#!/usr/bin/env python3
"""Genera y sirve un modelo de prueba lento para E2E Android.

El fixture valida rangos HTTP, reanudación, SHA y ciclo de vida del servicio;
no es un modelo LiteRT-LM y no valida inferencia Gemma.
"""

from __future__ import annotations

import argparse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import time


def crear_fixture(path: Path, size: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    block = bytes(range(256)) * 256  # 64 KiB deterministas
    with path.open("wb") as out:
        faltan = size
        while faltan:
            chunk = block[: min(len(block), faltan)]
            out.write(chunk)
            faltan -= len(chunk)


def servidor(path: Path, port: int, pausa: float) -> None:
    size = path.stat().st_size

    class Handler(BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            if self.path.split("?", 1)[0] != "/modelo.litertlm":
                self.send_error(404)
                return
            rango = self.headers.get("Range")
            print(f"GET range={rango or 'none'}", flush=True)
            inicio = 0
            if rango:
                try:
                    inicio = int(rango.removeprefix("bytes=").split("-", 1)[0])
                except ValueError:
                    self.send_error(400)
                    return
            if inicio >= size:
                self.send_response(416)
                self.send_header("Content-Range", f"bytes */{size}")
                self.end_headers()
                return
            fin = size - 1
            self.send_response(206 if rango else 200)
            self.send_header("Accept-Ranges", "bytes")
            self.send_header("Content-Length", str(size - inicio))
            if rango:
                self.send_header("Content-Range", f"bytes {inicio}-{fin}/{size}")
            self.end_headers()
            try:
                enviados = 0
                with path.open("rb") as source:
                    source.seek(inicio)
                    while True:
                        data = source.read(64 * 1024)
                        if not data:
                            break
                        self.wfile.write(data)
                        self.wfile.flush()
                        enviados += len(data)
                        if pausa:
                            time.sleep(pausa)
                print(f"GET complete start={inicio} sent={enviados}", flush=True)
            except (BrokenPipeError, ConnectionResetError):
                print(f"GET disconnected start={inicio} sent={enviados}", flush=True)

        def log_message(self, _format: str, *_args: object) -> None:
            pass

    ThreadingHTTPServer(("0.0.0.0", port), Handler).serve_forever()


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("mode", choices=("prepare", "serve"))
    parser.add_argument("path", type=Path)
    parser.add_argument("--size", type=int, default=32 * 1024 * 1024)
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--delay", type=float, default=0.25)
    args = parser.parse_args()
    if args.mode == "prepare":
        crear_fixture(args.path, args.size)
    else:
        servidor(args.path, args.port, args.delay)


if __name__ == "__main__":
    main()
