"""Annotation store validation, autosave and JSONL export."""

import http.client
import json
import threading
import urllib.request

import numpy as np
import pytest
from PIL import Image

from tools.annotate import AnnotationStore, AnnotatorServer, Handler


def _manifest(tmp_path, kind="hole-eval", face_type="single") -> None:
    image = tmp_path / "image.png"
    Image.fromarray(np.zeros((64, 64, 3), dtype=np.uint8)).save(image)
    (tmp_path / "manifest.json").write_text(
        json.dumps(
            {
                "version": 1,
                "kind": kind,
                "items": [
                    {
                        "id": "item-0",
                        "path": str(image),
                        "face_type": face_type,
                        "source_id": "source",
                        "spot": 0,
                        "width": 64,
                        "height": 64,
                        "initial": {
                            "status": "unreviewed",
                            "holes": [],
                            "damage": [],
                            "note": "",
                        },
                        "suggestions": [],
                    }
                ],
            }
        )
    )


def test_save_item_persists_and_exports(tmp_path) -> None:
    _manifest(tmp_path)
    store = AnnotationStore(tmp_path / "manifest.json")
    annotation = store.save_item(
        {
            "id": "item-0",
            "status": "ok",
            "holes": [[0, 10.5, 20.5]],
            "damage": [[0, 1, 2, 8, 9]],
            "note": "checked",
        }
    )
    assert annotation["status"] == "ok"
    reloaded = AnnotationStore(tmp_path / "manifest.json")
    assert reloaded.merged_items()[0]["annotation"]["holes"] == [
        [0, 10.5, 20.5]
    ]
    record = json.loads(
        (tmp_path / "annotations.jsonl").read_text().splitlines()[0]
    )
    assert record["id"] == "item-0"
    assert record["damage"] == [[0, 1.0, 2.0, 8.0, 9.0]]
    assert record["note"] == "checked"


def test_rim_points_persist_and_export(tmp_path) -> None:
    _manifest(tmp_path, kind="rim-eval")
    store = AnnotationStore(tmp_path / "manifest.json")
    rim = [[1, 2], [3, 4], [5, 6], [7, 8]]
    annotation = store.save_item(
        {"id": "item-0", "status": "ok", "rim": rim}
    )
    assert annotation["rim"] == [[1.0, 2.0], [3.0, 4.0], [5.0, 6.0], [7.0, 8.0]]
    record = json.loads(
        (tmp_path / "annotations.jsonl").read_text().splitlines()[0]
    )
    assert record["rim"] == rim


def test_rim_rejects_too_many_points(tmp_path) -> None:
    _manifest(tmp_path, kind="rim-eval")
    store = AnnotationStore(tmp_path / "manifest.json")
    with pytest.raises(ValueError, match="at most four points"):
        store.save_item(
            {
                "id": "item-0",
                "status": "ok",
                "rim": [[1, 2], [3, 4], [5, 6], [7, 8], [9, 10]],
            }
        )


def test_multispot_rim_groups_round_trip(tmp_path) -> None:
    _manifest(tmp_path, kind="image-annotation", face_type="3spot-triangular")
    store = AnnotationStore(tmp_path / "manifest.json")
    rim = [
        [[1, 2], [3, 4], [5, 6], [7, 8]],
        [[9, 10], [11, 12], [13, 14], [15, 16]],
        [],
    ]
    annotation = store.save_item(
        {
            "id": "item-0",
            "status": "ok",
            "face_type": "3spot-triangular",
            "rim": rim,
        }
    )
    assert annotation["rim"] == rim
    reloaded = AnnotationStore(tmp_path / "manifest.json")
    assert reloaded.merged_items()[0]["annotation"]["rim"] == rim


def test_ifaa_five_spot_rim_groups_round_trip(tmp_path) -> None:
    _manifest(tmp_path, kind="image-annotation", face_type="ifaa5-spot")
    store = AnnotationStore(tmp_path / "manifest.json")
    rim = [
        [[1, 2], [3, 4], [5, 6], [7, 8]],
        [[9, 10], [11, 12], [13, 14], [15, 16]],
        [],
        [],
        [],
    ]
    annotation = store.save_item(
        {
            "id": "item-0",
            "status": "ok",
            "face_type": "ifaa5-spot",
            "rim": rim,
        }
    )
    assert annotation["rim"] == rim
    reloaded = AnnotationStore(tmp_path / "manifest.json")
    assert reloaded.merged_items()[0]["annotation"]["rim"] == rim


def test_base_audit_accepts_clean_status(tmp_path) -> None:
    _manifest(tmp_path, kind="base-audit")
    store = AnnotationStore(tmp_path / "manifest.json")
    assert store.save_item({"id": "item-0", "status": "clean"})["status"] == "clean"


def test_invalid_annotations_are_rejected(tmp_path) -> None:
    _manifest(tmp_path)
    store = AnnotationStore(tmp_path / "manifest.json")
    with pytest.raises(ValueError, match="outside image"):
        store.save_item(
            {"id": "item-0", "status": "ok", "holes": [[0, 99, 1]]}
        )
    with pytest.raises(ValueError, match="invalid status"):
        store.save_item({"id": "item-0", "status": "bogus"})
    with pytest.raises(ValueError, match="unknown item"):
        store.save_item({"id": "missing", "status": "ok"})


def test_server_serves_manifest_image_and_save(tmp_path) -> None:
    _manifest(tmp_path)
    store = AnnotationStore(tmp_path / "manifest.json")
    server = AnnotatorServer(("127.0.0.1", 0), Handler, store)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    base = f"http://127.0.0.1:{server.server_port}"
    try:
        manifest = json.loads(opener.open(f"{base}/api/manifest").read())
        assert manifest["items"][0]["id"] == "item-0"
        image = opener.open(f"{base}/image/item-0").read()
        assert image[:8] == b"\x89PNG\r\n\x1a\n"
        request = urllib.request.Request(
            f"{base}/api/save",
            data=json.dumps(
                {"id": "item-0", "status": "ok", "holes": [[0, 5, 6]]}
            ).encode(),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        response = json.loads(opener.open(request).read())
        assert response["ok"] is True
        assert store.merged_items()[0]["annotation"]["holes"] == [[0, 5.0, 6.0]]
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)

@pytest.fixture
def served(tmp_path):
    _manifest(tmp_path)
    store = AnnotationStore(tmp_path / "manifest.json")
    server = AnnotatorServer(("127.0.0.1", 0), Handler, store)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    yield server
    server.shutdown()
    server.server_close()
    thread.join(timeout=5)


def _request(server, method, path, body=None, headers=None):
    connection = http.client.HTTPConnection("127.0.0.1", server.server_port)
    try:
        connection.request(method, path, body=body, headers=headers or {})
        response = connection.getresponse()
        return response.status, response.read()
    finally:
        connection.close()


@pytest.mark.parametrize(
    "payload",
    [
        [],
        {"id": ["item-0"]},
        {"id": "item-0", "status": ["ok"]},
        {"id": "item-0", "holes": 5},
        {"id": "item-0", "face_type": {"a": 1}},
    ],
)
def test_server_rejects_malformed_payloads_with_400(served, payload) -> None:
    status, _ = _request(
        served,
        "POST",
        "/api/save",
        json.dumps(payload),
        {"Content-Type": "application/json"},
    )

    assert status == 400


def test_server_rejects_non_numeric_content_length(served) -> None:
    status, _ = _request(
        served, "POST", "/api/save", "{}", {"Content-Length": "abc"}
    )

    assert status == 400


def test_server_rejects_foreign_host_header(served) -> None:
    status, _ = _request(
        served, "GET", "/api/manifest", headers={"Host": "evil.example"}
    )

    assert status == 403


def test_server_rejects_foreign_origin_on_save(served) -> None:
    status, _ = _request(
        served,
        "POST",
        "/api/save",
        json.dumps({"id": "item-0", "status": "ok"}),
        {"Origin": "http://evil.example"},
    )

    assert status == 403
    assert served.store.merged_items()[0]["annotation"]["status"] == (
        "unreviewed"
    )


def test_server_accepts_same_origin_save(served) -> None:
    origin = f"http://127.0.0.1:{served.server_port}"

    status, _ = _request(
        served,
        "POST",
        "/api/save",
        json.dumps({"id": "item-0", "status": "ok"}),
        {"Origin": origin},
    )

    assert status == 200


def test_save_leaves_no_temporary_files(tmp_path) -> None:
    _manifest(tmp_path)
    store = AnnotationStore(tmp_path / "manifest.json")

    store.save_item({"id": "item-0", "status": "ok"})

    assert sorted(path.name for path in tmp_path.iterdir()) == [
        "annotations.json",
        "annotations.jsonl",
        "image.png",
        "manifest.json",
    ]
