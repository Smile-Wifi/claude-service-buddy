import base64, os, sys, time
sys.path.insert(0, os.path.dirname(__file__))
from _lib import Base, SB, call, upload, record
from huggingface_hub import InferenceClient

class handler(Base):
    def run(self, uid, mid, body):
        img = body["image"]
        if img.startswith("data:"):
            raw = base64.b64decode(img.split(",", 1)[1])
        elif img.startswith(SB + "/storage/"):
            raw = call(img, raw=True)
        else:
            raise ValueError("Image must be a data URL or a poster from your bucket")
        client = InferenceClient(provider="fal-ai", api_key=os.environ["HF_TOKEN"])
        video = client.image_to_video(
            raw,
            prompt=body.get("prompt", "Slow cinematic zoom in"),
            model=os.environ.get("HF_VIDEO_MODEL", "Wan-AI/Wan2.2-I2V-A14B"),  # pick a model your provider serves
        )
        path = f"{uid}/videos/{int(time.time())}.mp4"
        url = upload(path, video, "video/mp4")
        record(mid, "video", body.get("prompt"), path, url, body.get("service_id"))
        return {"video": url}
