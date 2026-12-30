"""Local browser annotator for hole centers and damage boxes.

Serves only the images listed in a pack manifest, on 127.0.0.1, with
no external requests. Annotations autosave next to the manifest as
``annotations.json`` plus a JSONL export.

Usage (from ``training/``)::

    uv run python -m tools.annotation_pack bases \
        --out ../debug_out/annotation/bases
    uv run python -m tools.annotate \
        ../debug_out/annotation/bases/manifest.json

The browser opens automatically. Keyboard: H/D/R modes, arrows navigate,
0/1/2 selects the spot, Delete removes the selected annotation, F fits,
Ctrl/Cmd+S saves.
"""

from __future__ import annotations

import argparse
import json
import math
import mimetypes
import threading
import webbrowser
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote

STATUSES = {
    "base-audit": {"unreviewed", "clean", "reject", "skip"},
    "hole-eval": {"unreviewed", "ok", "reject", "skip"},
    "rim-eval": {"unreviewed", "ok", "reject", "skip"},
    "image-annotation": {"unreviewed", "ok", "reject", "skip"},
}
FACE_TYPES = {
    "single",
    "spot",
    "3spot-vertical",
    "3spot-triangular",
    "ifaa5-spot",
}
SINGLE_FACE_TYPES = {"single", "spot"}
MAX_POST_BYTES = 2 << 20


def _finite(value: object) -> bool:
    return isinstance(value, (int, float)) and math.isfinite(value)


class AnnotationStore:
    """Manifest + autosaved annotations, with a JSONL export."""

    def __init__(self, manifest_path: str | Path):
        self.manifest_path = Path(manifest_path)
        self.manifest = json.loads(self.manifest_path.read_text())
        self.kind = self.manifest["kind"]
        self.items = self.manifest["items"]
        self.by_id = {item["id"]: item for item in self.items}
        self.path = self.manifest_path.parent / "annotations.json"
        self.export_path = self.manifest_path.parent / "annotations.jsonl"
        self.state = self._load()

    def _load(self) -> dict[str, object]:
        if not self.path.exists():
            return {"version": 1, "kind": self.kind, "items": {}}
        state = json.loads(self.path.read_text())
        if not isinstance(state.get("items"), dict):
            raise ValueError(f"{self.path}: items must be an object")
        return state

    def _default(self, item: dict[str, object]) -> dict[str, object]:
        initial = item.get("initial", {})
        return {
            "status": initial.get("status", "unreviewed"),
            "face_type": item.get("face_type", "single"),
            "holes": initial.get("holes", []),
            "damage": initial.get("damage", []),
            "rim": initial.get("rim", []),
            "note": initial.get("note", ""),
        }

    def merged_items(self) -> list[dict[str, object]]:
        merged = []
        for item in self.items:
            annotation = self.state["items"].get(item["id"])
            merged.append(
                {
                    **item,
                    "annotation": {
                        "face_type": item.get("face_type", "single"),
                        **(annotation or self._default(item)),
                    },
                }
            )
        return merged

    def _validate(self, item: dict[str, object], payload: dict) -> dict:
        allowed = STATUSES.get(self.kind, set().union(*STATUSES.values()))
        status = payload.get("status", "unreviewed")
        if status not in allowed:
            raise ValueError(f"invalid status: {status!r}")
        width, height = item["width"], item["height"]
        face_type = payload.get(
            "face_type", item.get("face_type", "single")
        )
        if face_type not in FACE_TYPES:
            raise ValueError(f"invalid face type: {face_type!r}")

        holes = []
        for hole in payload.get("holes", []):
            if not isinstance(hole, list) or len(hole) != 3:
                raise ValueError("hole must be [spot, x, y]")
            spot, x, y = hole
            if not isinstance(spot, int) or not 0 <= spot <= 4:
                raise ValueError("hole spot must be 0..4")
            if not (_finite(x) and _finite(y)):
                raise ValueError("hole coordinates must be finite")
            if not (0 <= x < width and 0 <= y < height):
                raise ValueError("hole outside image")
            holes.append([spot, float(x), float(y)])

        damage = []
        for box in payload.get("damage", []):
            if not isinstance(box, list) or len(box) != 5:
                raise ValueError("damage must be [spot, x, y, width, height]")
            spot, x, y, w, h = box
            if not isinstance(spot, int) or not 0 <= spot <= 4:
                raise ValueError("damage spot must be 0..4")
            if not all(_finite(value) for value in (x, y, w, h)):
                raise ValueError("damage coordinates must be finite")
            if w <= 0 or h <= 0:
                raise ValueError("damage box must be positive")
            if not (0 <= x < width and 0 <= y < height):
                raise ValueError("damage box outside image")
            if x + w > width or y + h > height:
                raise ValueError("damage box extends outside image")
            damage.append([spot, float(x), float(y), float(w), float(h)])

        raw_rim = payload.get("rim", [])
        if not isinstance(raw_rim, list):
            raise ValueError("rim must be a list")
        single_face = face_type in SINGLE_FACE_TYPES
        is_flat = (
            bool(raw_rim)
            and isinstance(raw_rim[0], list)
            and len(raw_rim[0]) == 2
            and isinstance(raw_rim[0][0], (int, float))
        )
        raw_groups = [raw_rim] if is_flat else raw_rim
        if single_face:
            raw_groups = raw_groups[:1]
        else:
            max_groups = 5 if face_type == "ifaa5-spot" else 3
            if len(raw_groups) > max_groups:
                raise ValueError("too many rim groups for this face type")
        groups = []
        for group in raw_groups:
            if not isinstance(group, list) or len(group) > 4:
                raise ValueError("each rim group must have at most four points")
            points = []
            for point in group:
                if not isinstance(point, list) or len(point) != 2:
                    raise ValueError("rim point must be [x, y]")
                x, y = point
                if not (_finite(x) and _finite(y)):
                    raise ValueError("rim coordinates must be finite")
                if not (0 <= x < width and 0 <= y < height):
                    raise ValueError("rim point outside image")
                points.append([float(x), float(y)])
            groups.append(points)
        rim = groups[0] if single_face and groups else groups

        note = payload.get("note", "")
        if not isinstance(note, str) or len(note) > 2000:
            raise ValueError("note must be a string of at most 2000 chars")
        return {
            "status": status,
            "face_type": face_type,
            "holes": holes,
            "damage": damage,
            "rim": rim,
            "note": note,
        }

    def save_item(self, payload: dict[str, object]) -> dict[str, object]:
        if not isinstance(payload, dict):
            raise ValueError("payload must be an object")
        item_id = payload.get("id")
        if not isinstance(item_id, str) or item_id not in self.by_id:
            raise ValueError(f"unknown item: {item_id!r}")
        annotation = self._validate(self.by_id[item_id], payload)
        self.state["items"][item_id] = annotation
        self.write()
        return annotation

    def write(self) -> None:
        self.state["updated_at"] = datetime.now(timezone.utc).isoformat()
        temporary = self.path.with_suffix(".tmp")
        temporary.write_text(json.dumps(self.state, indent=2) + "\n")
        temporary.replace(self.path)
        export_temporary = self.export_path.with_suffix(".jsonl.tmp")
        with export_temporary.open("w") as handle:
            for item in self.items:
                annotation = self.state["items"].get(
                    item["id"], self._default(item)
                )
                record = {
                    "id": item["id"],
                    "image": item["path"],
                    "source_id": item["source_id"],
                    "face_type": item["face_type"],
                    "spot": item["spot"],
                    "width": item["width"],
                    "height": item["height"],
                    **annotation,
                }
                handle.write(json.dumps(record) + "\n")
        export_temporary.replace(self.export_path)


class AnnotatorServer(ThreadingHTTPServer):
    daemon_threads = True

    def __init__(self, address, handler, store: AnnotationStore):
        super().__init__(address, handler)
        self.store = store


class Handler(BaseHTTPRequestHandler):
    server: AnnotatorServer

    def log_message(self, format: str, *args) -> None:
        return

    def _local_origin_only(self) -> bool:
        """Refuses requests a hostile web page could send to this
        loopback port: a rebound DNS name in ``Host``, or a foreign
        ``Origin`` on a cross-site form or fetch."""
        port = self.server.server_port
        hosts = {f"127.0.0.1:{port}", f"localhost:{port}"}
        origin = self.headers.get("Origin")
        if self.headers.get("Host") not in hosts or (
            origin is not None
            and origin not in {f"http://{host}" for host in hosts}
        ):
            self._json(403, {"error": "forbidden"})
            return False
        return True

    def _send(self, status: int, body: bytes, content_type: str) -> None:
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def _json(self, status: int, payload: object) -> None:
        self._send(status, json.dumps(payload).encode(), "application/json")

    def do_GET(self) -> None:
        if not self._local_origin_only():
            return
        if self.path in ("/", "/index.html"):
            html = Path(__file__).with_name("annotator.html").read_bytes()
            self._send(200, html, "text/html; charset=utf-8")
            return
        if self.path == "/api/manifest":
            self._json(
                200,
                {
                    "kind": self.server.store.kind,
                    "items": self.server.store.merged_items(),
                },
            )
            return
        if self.path.startswith("/image/"):
            item_id = unquote(self.path[len("/image/") :])
            item = self.server.store.by_id.get(item_id)
            if item is None:
                self._json(404, {"error": "unknown image"})
                return
            path = Path(item["path"])
            if not path.is_file():
                self._json(404, {"error": "image missing"})
                return
            content_type = mimetypes.guess_type(path.name)[0] or "image/jpeg"
            self._send(200, path.read_bytes(), content_type)
            return
        self._json(404, {"error": "not found"})

    def do_POST(self) -> None:
        if not self._local_origin_only():
            return
        if self.path != "/api/save":
            self._json(404, {"error": "not found"})
            return
        try:
            length = int(self.headers.get("Content-Length", 0))
        except ValueError:
            length = 0
        if length <= 0 or length > MAX_POST_BYTES:
            self._json(400, {"error": "invalid body size"})
            return
        try:
            payload = json.loads(self.rfile.read(length))
            annotation = self.server.store.save_item(payload)
        except (ValueError, json.JSONDecodeError) as error:
            self._json(400, {"error": str(error)})
            return
        except TypeError:
            self._json(400, {"error": "malformed annotation"})
            return
        self._json(200, {"ok": True, "annotation": annotation})


def serve(manifest: Path, *, port: int = 0, open_browser: bool = True) -> None:
    store = AnnotationStore(manifest)
    server = AnnotatorServer(("127.0.0.1", port), Handler, store)
    url = f"http://127.0.0.1:{server.server_port}/"
    print(f"annotating {len(store.items)} images -> {url}")
    print(f"autosaving to {store.path}")
    if open_browser:
        threading.Timer(0.4, lambda: webbrowser.open(url)).start()
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--port", type=int, default=0)
    parser.add_argument("--no-browser", action="store_true")
    args = parser.parse_args()
    serve(args.manifest, port=args.port, open_browser=not args.no_browser)


if __name__ == "__main__":
    main()