import json, os, urllib.request, urllib.error
from http.server import BaseHTTPRequestHandler

SB = os.environ.get("SUPABASE_URL", "").rstrip("/")
KEY = os.environ.get("SUPABASE_SERVICE_ROLE_KEY", "")

def svc(extra=None):
    h = {"apikey": KEY, "Authorization": "Bearer " + KEY}
    h.update(extra or {})
    return h

def call(url, method="GET", data=None, headers=None, raw=False):
    body = data if isinstance(data, (bytes, type(None))) else json.dumps(data).encode()
    req = urllib.request.Request(url, data=body, method=method, headers=headers or {})
    with urllib.request.urlopen(req, timeout=240) as r:
        out = r.read()
    return out if raw else (json.loads(out) if out else None)

def user_id(auth_header):
    return call(SB + "/auth/v1/user", headers={"Authorization": auth_header, "apikey": KEY})["id"]

def merchant_id(uid):
    rows = call(f"{SB}/rest/v1/merchants?user_id=eq.{uid}&select=id", headers=svc())
    return rows[0]["id"] if rows else None

def upload(path, data, ctype):
    call(f"{SB}/storage/v1/object/ads/{path}", "POST", data, svc({"Content-Type": ctype, "x-upsert": "true"}), raw=True)
    return f"{SB}/storage/v1/object/public/ads/{path}"

def record(mid, kind, prompt, path, url, service_id):
    call(f"{SB}/rest/v1/ad_assets", "POST",
         {"merchant_id": mid, "service_id": service_id or None, "kind": kind, "prompt": prompt, "path": path, "url": url},
         svc({"Content-Type": "application/json", "Prefer": "return=minimal"}), raw=True)

class Base(BaseHTTPRequestHandler):
    def _send(self, code, obj):
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps(obj).encode())

    def do_POST(self):
        try:
            uid = user_id(self.headers.get("Authorization", ""))
            mid = merchant_id(uid)
            if not mid:
                return self._send(403, {"error": "Create a merchant profile first"})
            body = json.loads(self.rfile.read(int(self.headers.get("content-length", 0))) or b"{}")
            self._send(200, self.run(uid, mid, body))
        except urllib.error.HTTPError as e:
            self._send(401 if e.code in (401, 403) else 502, {"error": f"Upstream error {e.code}"})
        except Exception as e:
            self._send(500, {"error": str(e)})
