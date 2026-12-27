#!/usr/bin/env python3
"""Genera con SpriteCook una hoja de 3 x 3 iconos en el estilo del juego y la guarda en `hojas/`.

    export SPRITECOOK_API_KEY=...      # nunca en el repositorio
    python3 tools/icons/spritecook.py --credits
    python3 tools/icons/spritecook.py nombre_de_hoja "a golden bell" "a red heart" ...   # nueve, en inglés

Cada hoja cuesta 12 créditos. Después, apunta sus casillas en `build.py` y ejecútalo. Más en `docs/spritecook.md`.
"""
import json
import os
import sys
import time
import urllib.request
from io import BytesIO
from pathlib import Path

from PIL import Image

URL = "https://api.spritecook.ai/mcp/"
SHEETS = Path(__file__).resolve().parent / "hojas"
MODEL = "gemini-nano-banana-3"
# La primera hoja (`basico`), en la cuenta del equipo: marca el estilo de las demás.
STYLE_ASSET = "c5627b10-c558-4128-845a-72a1b7dabdb0"
STYLE = (
    "premium hand-painted fantasy RPG ability icons, visible confident brush strokes, saturated colours, bright rim light, "
    "strong light-dark contrast, crisp dark painted edge around every shape, no plastic look"
)
PROMPT = (
    "Icon sheet for a wizard game: exactly 9 separate icons in an even 3x3 grid, one centered object per cell, all the same size, "
    "wide empty gaps between them, no frames, no text, no labels. {rows}. Bold simple chunky silhouettes readable at 20 pixels, "
    "few details, consistent top-left light. Same painting style as the reference."
)


class Client:
    def __init__(self):
        self.session, self.count = None, 0
        self.ask("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "game-icons", "version": "1.0"}})
        self.ask("notifications/initialized", None, False)

    def ask(self, method, params, answer=True):
        self.count += 1
        body = {"jsonrpc": "2.0", "method": method} | ({"params": params} if params is not None else {}) | ({"id": self.count} if answer else {})
        head = {
            "Authorization": "Bearer " + os.environ["SPRITECOOK_API_KEY"],
            "Content-Type": "application/json",
            "Accept": "application/json, text/event-stream",
            "User-Agent": "game-icons/1.0",
        }
        if self.session:
            head["Mcp-Session-Id"] = self.session
        with urllib.request.urlopen(urllib.request.Request(URL, json.dumps(body).encode(), head), timeout=120) as r:
            self.session = r.headers.get("Mcp-Session-Id") or self.session
            text = r.read().decode()
        for line in text.splitlines():
            if answer and line.startswith("data:") and (got := json.loads(line[5:])).get("id") == self.count:
                return got["result"]
        return json.loads(text)["result"] if answer else None

    def tool(self, name, **args):
        r = self.ask("tools/call", {"name": name, "arguments": args})
        return r.get("structuredContent") or json.loads(r["content"][0]["text"])


def main():
    sc = Client()
    if sys.argv[1:] == ["--credits"]:
        print(sc.tool("get_credit_balance")["total_credits"])
        return
    name, items = sys.argv[1], sys.argv[2:]
    if len(items) != 9:
        sys.exit("Hacen falta nueve dibujos")
    rows = ". ".join(f"row {r + 1}: " + "; ".join(items[r * 3 : r * 3 + 3]) for r in range(3))
    job = sc.tool(
        "generate_game_art", prompt=PROMPT.format(rows=rows), style=STYLE, model=MODEL, pixel=False, width=512, height=512,
        aspect_ratio="1:1", smart_crop=False, bg_mode="transparent", resolution="1K", style_asset_ids=[STYLE_ASSET],
    )  # fmt: skip
    print("créditos que quedan:", job.get("credits_remaining"))
    for _ in range(40):
        done = sc.tool("check_job_status", job_id=job["job_id"])
        if done.get("assets"):
            with urllib.request.urlopen(done["assets"][0]["sprite_url"], timeout=60) as r:
                Image.open(BytesIO(r.read())).convert("RGBA").save(SHEETS / f"{name}.webp", quality=94, method=6)
            return
        time.sleep(6)
    sys.exit(f"No terminó: {done.get('status')}")


if __name__ == "__main__":
    main()
