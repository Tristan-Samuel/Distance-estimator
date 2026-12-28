from __future__ import annotations

from flask import Flask, abort, g, redirect, render_template, request, session, url_for

from distance_server import store


def register_admin(app: Flask) -> None:
    @app.before_request
    def load_web_user():
        g.user = None
        user_id = session.get("user_id")
        if user_id:
            g.user = store.get_user(user_id)
            if g.user is None:
                session.clear()

    @app.context_processor
    def shell():
        user = getattr(g, "user", None)
        return {
            "current_user": user,
            "is_admin": bool(user and store.is_admin_email(user["email"])),
        }

    def require_login():
        if g.user is None:
            return redirect(url_for("login", next=request.path))
        return None

    def require_access(user_id: int):
        if g.user["id"] != user_id and not store.is_admin_email(g.user["email"]):
            abort(403)
        user = store.get_user(user_id)
        if user is None:
            abort(404)
        return user

    @app.get("/")
    def home():
        if g.user is None:
            return render_template("home.html")
        if store.is_admin_email(g.user["email"]):
            return redirect(url_for("admin_users"))
        return redirect(url_for("me"))

    @app.get("/me")
    def me():
        if (response := require_login()) is not None:
            return response
        return _user_page(g.user)

    @app.get("/admin")
    def admin_users():
        if (response := require_login()) is not None:
            return response
        if not store.is_admin_email(g.user["email"]):
            abort(403)
        rows = []
        for user in store.list_users():
            tables = store.load_tables(user["id"])
            rows.append(
                {
                    "user": user,
                    "measurements": len(tables.get("measurements") or []),
                    "calibrations": len(tables.get("calibrations") or []),
                }
            )
        return render_template("admin_users.html", rows=rows)

    @app.get("/admin/users/<int:user_id>")
    def admin_user(user_id: int):
        if (response := require_login()) is not None:
            return response
        return _user_page(require_access(user_id))

    @app.post("/admin/users/<int:user_id>/devices/<int:device_id>/revoke")
    def revoke_device(user_id: int, device_id: int):
        if (response := require_login()) is not None:
            return response
        user = require_access(user_id)
        if any(device["id"] == device_id for device in store.list_devices(user["id"])):
            store.revoke_token(device_id)
        return redirect(request.referrer or url_for("admin_user", user_id=user_id))

    @app.errorhandler(403)
    def forbidden(_exc):
        return render_template("auth_error.html", message="You don't have access to that page."), 403

    @app.errorhandler(404)
    def not_found(_exc):
        if request.path.startswith("/api/"):
            return {"error": "Not found."}, 404
        return render_template("auth_error.html", message="Not found."), 404


def _user_page(user):
    tables = store.load_tables(user["id"])
    measurements = sorted(tables.get("measurements") or [], key=lambda row: row.get("updatedAt") or "", reverse=True)
    logs = sorted(tables.get("eventLog") or [], key=lambda row: row.get("updatedAt") or "", reverse=True)
    return render_template(
        "user.html",
        user=user,
        measurements=measurements[:80],
        calibrations=tables.get("calibrations") or [],
        logs=logs[:80],
        devices=store.list_devices(user["id"]),
    )
