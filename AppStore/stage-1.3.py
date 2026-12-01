#!/usr/bin/env python3
"""Stage Just Hashi 1.3 on iOS, Mac, Apple TV and Vision Pro. Never submits.

    python3 AppStore/stage-1.3.py <step> [...]

  create       the 1.3 version per platform (release after approval)
  text         description, keywords, What's New, review notes
  attach       attach the newest VALID 1.3 build per platform
  shots        add the trial-mode shot to the iOS iPhone 6.5" set, second place
  gate         Apple's readiness check: a draft reviewSubmission per platform (not submitted)
  status       read back

Review notes: each platform keeps the notes of the version before (they carry
that platform's controls); the "NEW IN 1.1" section is dropped and
metadata/review-notes-1.3-addendum.txt appended. Apple TV gets no marks, so
its description loses the sentence and the free-tier item about them.
iPhone Duo screenshots go up with studio/appstoreconnect/tools/duo_record.py hashi.

Credentials come from studio/appstoreconnect (asc.py); no ids or keys live here.
"""
import hashlib, importlib.util, json, os, re, sys, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
META = os.path.join(HERE, "metadata")
ASC = os.path.join(HERE, "..", "..", "..", "studio", "appstoreconnect", "asc.py")
spec = importlib.util.spec_from_file_location("asc", ASC)
asc = importlib.util.module_from_spec(spec)
sys.argv, _argv = sys.argv[:1], sys.argv
spec.loader.exec_module(asc)
sys.argv = _argv

APP = "6799235188"
VERSION = "1.3"
PLATFORMS = {"IOS": "ios", "MAC_OS": "mac", "TV_OS": "tv", "VISION_OS": "vision"}
URL = "https://kaikunze.de/justhashi/"   # justpuzzles.app/hashi/privacy/ is still 404


def call(method, path, params=None, body=None, ok=True):
    r = asc.call(method, path, params=params, body=body)
    if ok and isinstance(r, dict) and "HTTP_ERROR" in r:
        raise SystemExit(f"{method} {path} failed: {json.dumps(r, indent=1)[:2000]}")
    return r


def text(name):
    return open(os.path.join(META, name), encoding="utf-8").read().strip()


def versions(platform):
    return call("GET", f"apps/{APP}/appStoreVersions", {"filter[platform]": platform, "limit": 20})["data"]


def version(platform):
    return next(v["id"] for v in versions(platform) if v["attributes"]["versionString"] == VERSION)


def previous(platform):
    """The live version before 1.3 on this platform."""
    live = [v for v in versions(platform) if v["attributes"]["appStoreState"] == "READY_FOR_SALE"]
    live.sort(key=lambda v: [int(x) for x in v["attributes"]["versionString"].split(".")], reverse=True)
    return live[0]["id"]


def loc(vid):
    return call("GET", f"appStoreVersions/{vid}/appStoreVersionLocalizations")["data"][0]["id"]


def description(platform):
    d = text("description.txt")
    if platform == "TV_OS":
        d = d.replace(" And when you know a corridor stays empty, hold it to mark it with a cross, "
                      "the pencil note paper solvers have always made.", "")
        d = d.replace(' "No bridge here" marks.', "")
    return d


def step_create():
    for p in PLATFORMS:
        if any(v["attributes"]["versionString"] == VERSION for v in versions(p)):
            print(p, "exists", version(p)); continue
        v = call("POST", "appStoreVersions", body={"data": {"type": "appStoreVersions",
            "attributes": {"platform": p, "versionString": VERSION, "releaseType": "AFTER_APPROVAL",
                           "copyright": "2026 Kai Kunze"},
            "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})
        print(p, "created", v["data"]["id"])


def notes_for(platform):
    old = call("GET", f"appStoreVersions/{previous(platform)}/appStoreReviewDetail", ok=False)
    base = (old.get("data") or {}).get("attributes", {}).get("notes") or text("review-notes.txt")
    base = re.split(r"\n\s*NEW IN 1\.1\b", base)[0].rstrip()
    add = text("review-notes-1.3-addendum.txt")
    if platform == "TV_OS":
        add = add.replace("\n\n\"No bridge here\" marks are free: press and hold an empty corridor "
                          "(Mac: hold the mouse button; keyboards: Shift and an arrow from a picked-up "
                          "island). Apple TV has no marks.", "")
        add = add.replace("\n\nThe app may ask for an App Store rating with the system's review prompt, "
                          "at most once per version, after the fifth solved puzzle and not in the first "
                          "three days.", "")
    return base + "\n\n" + add


def step_text():
    for p, s in PLATFORMS.items():
        vid = version(p)
        attrs = {"description": description(p), "keywords": text("keywords.txt"),
                 "whatsNew": text(f"whatsnew-1.3-{s}.txt"), "supportUrl": URL, "marketingUrl": URL}
        lid = loc(vid)
        call("PATCH", f"appStoreVersionLocalizations/{lid}", body={"data": {
            "type": "appStoreVersionLocalizations", "id": lid, "attributes": attrs}})
        review = {"contactFirstName": "Kai", "contactLastName": "Kunze", "contactPhone": "+4972544577",
                  "contactEmail": "kai.kunze@gmail.com", "demoAccountRequired": False,
                  "notes": notes_for(p)}
        have = call("GET", f"appStoreVersions/{vid}/appStoreReviewDetail", ok=False)
        if have.get("data"):
            rid = have["data"]["id"]
            call("PATCH", f"appStoreReviewDetails/{rid}", body={"data": {
                "type": "appStoreReviewDetails", "id": rid, "attributes": review}})
        else:
            call("POST", "appStoreReviewDetails", body={"data": {
                "type": "appStoreReviewDetails", "attributes": review,
                "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
        print(p, "text staged, notes", len(review["notes"]), "chars")


def step_attach():
    for p in PLATFORMS:
        r = call("GET", "builds", {"filter[app]": APP, "filter[processingState]": "VALID",
                                   "filter[preReleaseVersion.version]": VERSION,
                                   "filter[preReleaseVersion.platform]": p, "sort": "-uploadedDate", "limit": 1})
        if not r["data"]:
            print(p, "no VALID build yet"); continue
        b = r["data"][0]
        call("PATCH", f"appStoreVersions/{version(p)}/relationships/build",
             body={"data": {"type": "builds", "id": b["id"]}})
        print(p, "attached", b["attributes"]["version"])


def upload(set_id, path):
    data = open(path, "rb").read()
    name = os.path.basename(path)
    shot = call("POST", "appScreenshots", body={"data": {"type": "appScreenshots",
        "attributes": {"fileName": name, "fileSize": len(data)},
        "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": set_id}}}}})["data"]
    for op in shot["attributes"]["uploadOperations"]:
        req = urllib.request.Request(op["url"], data=data[op["offset"]:op["offset"] + op["length"]],
                                     method=op["method"])
        for h in op["requestHeaders"]:
            req.add_header(h["name"], h["value"])
        urllib.request.urlopen(req).read()
    call("PATCH", f"appScreenshots/{shot['id']}", body={"data": {"type": "appScreenshots", "id": shot["id"],
        "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
    return shot["id"]


def step_shots():
    """light-02b-trial goes second in the iPhone 6.5" set (the set shows
    light shots; dark ones are for the site)."""
    lid = loc(version("IOS"))
    sets = call("GET", f"appStoreVersionLocalizations/{lid}/appScreenshotSets")["data"]
    s = next(x for x in sets if x["attributes"]["screenshotDisplayType"] == "APP_IPHONE_65")
    shots = call("GET", f"appScreenshotSets/{s['id']}/appScreenshots")["data"]
    if any(x["attributes"]["fileName"].endswith("02b-trial.png") for x in shots):
        print("trial shot already there"); return
    new = upload(s["id"], os.path.join(HERE, "screenshots", "iphone-65", "light-02b-trial.png"))
    order = [x["id"] for x in shots]
    order.insert(1, new)
    call("PATCH", f"appScreenshotSets/{s['id']}/relationships/appScreenshots",
         body={"data": [{"type": "appScreenshots", "id": i} for i in order]})
    print("trial shot uploaded at position 2 of", len(order))


def step_gate():
    for p in PLATFORMS:
        vid = version(p)
        subs = call("GET", "reviewSubmissions", {"filter[app]": APP, "filter[platform]": p})["data"]
        draft = next((x for x in subs if x["attributes"]["state"] == "READY_FOR_REVIEW"), None)
        sid = draft["id"] if draft else call("POST", "reviewSubmissions", body={"data": {
            "type": "reviewSubmissions", "attributes": {"platform": p},
            "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})["data"]["id"]
        if not call("GET", f"reviewSubmissions/{sid}/items")["data"]:
            r = call("POST", "reviewSubmissionItems", ok=False, body={"data": {
                "type": "reviewSubmissionItems", "relationships": {
                    "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sid}},
                    "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
            if "HTTP_ERROR" in r:
                print(p, "gate refused, draft", sid, json.dumps(r)[:1200]); continue
        print(p, "gate passed; draft", sid, "(not submitted)")


def step_status():
    for p in PLATFORMS:
        vid = version(p)
        v = call("GET", f"appStoreVersions/{vid}", {"include": "build"})
        a = v["data"]["attributes"]
        la = call("GET", f"appStoreVersionLocalizations/{loc(vid)}")["data"]["attributes"]
        print(p, vid, a["appStoreState"], "build", [b["attributes"]["version"] for b in v.get("included", [])],
              "desc", len(la.get("description") or ""), "whatsNew", bool(la.get("whatsNew")),
              "keywords", la.get("keywords"))


STEPS = {"create": step_create, "text": step_text, "attach": step_attach, "shots": step_shots,
         "gate": step_gate, "status": step_status}
if __name__ == "__main__":
    for s in sys.argv[1:] or ["status"]:
        STEPS[s]()
