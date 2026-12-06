"""Reference Studio helper: read the 3D pose of the people in a picture.

usage:  pose_from_picture.py IMAGE OUT.json      (writes {"people": [[[x,y,z] x33], ...]})
        pose_from_picture.py --setup             (downloads the pose model once)

Uses Google's MediaPipe Pose Landmarker (free, runs offline on your PC after setup).
World landmarks are in metres around the hips: x right, y down, z away from the camera.
"""
import json
import os
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
MODEL = os.path.join(HERE, "pose_landmarker_heavy.task")
URL = ("https://storage.googleapis.com/mediapipe-models/pose_landmarker/"
       "pose_landmarker_heavy/float16/latest/pose_landmarker_heavy.task")


def ensure_model():
    if os.path.exists(MODEL) and os.path.getsize(MODEL) > 1_000_000:
        return
    print("Downloading the pose model (about 30 MB, one time)...")
    tmp = MODEL + ".part"
    urllib.request.urlretrieve(URL, tmp)
    os.replace(tmp, MODEL)


FACE_MODEL = os.path.join(HERE, "face_landmarker.task")
FACE_URL = ("https://storage.googleapis.com/mediapipe-models/face_landmarker/"
            "face_landmarker/float16/latest/face_landmarker.task")


def ensure_face_model():
    if os.path.exists(FACE_MODEL) and os.path.getsize(FACE_MODEL) > 1_000_000:
        return
    print("Downloading the face model (about 4 MB, one time)...")
    tmp = FACE_MODEL + ".part"
    urllib.request.urlretrieve(FACE_URL, tmp)
    os.replace(tmp, FACE_MODEL)


def read_face(image_path, out_path):
    import math
    import numpy as np
    from PIL import Image
    import mediapipe as mp
    from mediapipe.tasks import python as mpt
    from mediapipe.tasks.python import vision

    ensure_face_model()
    rgb = np.asarray(Image.open(image_path).convert("RGB"))
    opts = vision.FaceLandmarkerOptions(
        base_options=mpt.BaseOptions(model_asset_path=FACE_MODEL),
        running_mode=vision.RunningMode.IMAGE,
        num_faces=3,
        output_face_blendshapes=True,
        output_facial_transformation_matrixes=True,
    )
    with vision.FaceLandmarker.create_from_options(opts) as det:
        res = det.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(rgb)))
    faces = []
    for i, shapes in enumerate(res.face_blendshapes):
        f = {"blendshapes": {c.category_name: float(c.score) for c in shapes}}
        if res.facial_transformation_matrixes and i < len(res.facial_transformation_matrixes):
            m = np.asarray(res.facial_transformation_matrixes[i])[:3, :3]
            yaw = math.degrees(math.atan2(-m[2, 0], math.hypot(m[0, 0], m[1, 0])))
            pitch = math.degrees(math.atan2(m[2, 1], m[2, 2]))
            roll = math.degrees(math.atan2(m[1, 0], m[0, 0]))
            f["head"] = [yaw, -pitch, roll]
        lms = res.face_landmarks[i]
        xs = [l.x for l in lms]
        ys = [l.y for l in lms]
        f["size"] = (max(xs) - min(xs)) * (max(ys) - min(ys))
        faces.append(f)
    faces.sort(key=lambda f: -f["size"])
    with open(out_path, "w", encoding="utf-8") as fh:
        json.dump({"image": image_path, "faces": faces}, fh)
    print("found %d faces" % len(faces))
    return 0 if faces else 1


def main():
    if len(sys.argv) >= 4 and sys.argv[1] == "--face":
        return read_face(sys.argv[2], sys.argv[3])
    if len(sys.argv) >= 2 and sys.argv[1] == "--setup":
        ensure_model()
        ensure_face_model()
        import mediapipe  # noqa: F401  (checks the install)
        print("Picture-to-pose is ready.")
        return 0
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    image_path, out_path = sys.argv[1], sys.argv[2]
    ensure_model()
    import numpy as np
    from PIL import Image
    import mediapipe as mp
    from mediapipe.tasks import python as mpt
    from mediapipe.tasks.python import vision

    rgb = np.asarray(Image.open(image_path).convert("RGB"))
    opts = vision.PoseLandmarkerOptions(
        base_options=mpt.BaseOptions(model_asset_path=MODEL),
        running_mode=vision.RunningMode.IMAGE,
        num_poses=4,
        min_pose_detection_confidence=0.3,
    )
    with vision.PoseLandmarker.create_from_options(opts) as det:
        res = det.detect(mp.Image(image_format=mp.ImageFormat.SRGB, data=np.ascontiguousarray(rgb)))
    people = []
    for i, world in enumerate(res.pose_world_landmarks):
        people.append([[float(l.x), float(l.y), float(l.z)] for l in world])
    # biggest person in the frame first
    sizes = []
    for img_lms in res.pose_landmarks:
        xs = [l.x for l in img_lms]
        ys = [l.y for l in img_lms]
        sizes.append((max(xs) - min(xs)) * (max(ys) - min(ys)))
    order = sorted(range(len(people)), key=lambda k: -sizes[k]) if sizes else []
    people = [people[k] for k in order]
    with open(out_path, "w", encoding="utf-8") as f:
        json.dump({"image": image_path, "people": people}, f)
    print("found %d people" % len(people))
    return 0 if people else 1


if __name__ == "__main__":
    sys.exit(main())
