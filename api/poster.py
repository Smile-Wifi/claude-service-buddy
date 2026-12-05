import base64, os, sys, time
sys.path.insert(0, os.path.dirname(__file__))
from _lib import Base, call, upload, record

class handler(Base):
    def run(self, uid, mid, body):
        payload = {
            "model": os.environ.get("META_IMAGE_MODEL", "muse-image"),  # confirm the id in Meta Model API docs
            "prompt": body["prompt"],
            "size": os.environ.get("META_IMAGE_SIZE", "1024x1024"),
            "n": 1,
        }
        item = call("https://api.meta.ai/v1/images/generations", "POST", payload,
                    {"Authorization": "Bearer " + os.environ["MODEL_API_KEY"], "Content-Type": "application/json"})["data"][0]
        img = base64.b64decode(item["b64_json"]) if item.get("b64_json") else call(item["url"], raw=True)
        path = f"{uid}/posters/{int(time.time())}.png"
        url = upload(path, img, "image/png")
        record(mid, "poster", body["prompt"], path, url, body.get("service_id"))
        return {"image": url}
