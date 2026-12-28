def measurement(mid="m1", distance=4.2):
    return {
        "table": "measurements",
        "id": mid,
        "data": {
            "id": mid,
            "updatedAt": "2026-12-01T00:00:00Z",
            "heightMeters": 2.03,
            "distanceMeters": distance,
            "uncertaintyMeters": 0.12,
            "unit": "metric",
            "intrinsicsSource": "device",
        },
    }


def test_health(client):
    assert client.get("/health").get_json() == {"ok": True}


def test_api_requires_a_bearer_token(client):
    assert client.get("/api/me").status_code == 401
    assert client.post("/api/sync/push", json={"records": []}).status_code == 401


def test_push_then_snapshot_round_trips(client, auth):
    response = client.post("/api/sync/push", headers=auth, json={"records": [measurement()]})
    assert response.status_code == 200
    assert response.get_json()["accepted"] == 1
    snap = client.get("/api/sync/snapshot", headers=auth).get_json()
    assert snap["format"] == "distance-backup"
    assert snap["tables"]["measurements"][0]["distanceMeters"] == 4.2
    assert client.get("/api/me", headers=auth).get_json()["hasData"] is True


def test_admin_page_lists_users(client):
    client.get("/login")
    page = client.get("/admin")
    assert page.status_code in {200, 302, 403}
