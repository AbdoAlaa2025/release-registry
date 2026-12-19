#!/usr/bin/env python3
"""ينشر SRC_PAT في كل ريبو إصدار عام — أمر واحد، بيتشغّل بس لما يبقى فيه توكن عنده صلاحية Secrets: write.

الاستخدام:
    python3 set_src_pat.py --token-file /home/sandbox/.vault/<token>/password \
        [--repos wird-releases riwaq-releases ...]

من غير --repos بيوزّع على كل ريبو إصدار عام في الحساب اللي فيه وركفلو بناء بيسحب سورس خاص.
لو التوكن مالوش صلاحية أسرار، السكربت بيقول بالحرف أي endpoint رجّع 403 وبس — مش بيحاول يلتف حولها.
"""
import argparse, base64, json, sys, urllib.request, urllib.error

API = "https://api.github.com"
OWNER = "AbdoAlaa2025"
# كل ريبو إصدار عام + الريبو الخاص اللي بيتبني منه (لو الريبو مالوش بناء، بنضيف السر برضه: مش بيضر)
REPOS = [
    "wird-releases", "riwaq-releases", "daleel-releases", "saydalyaty-releases",
    "aladdin-ads-releases", "farmworld-releases", "arabyti-releases",
    "qahwa-releases", "newzy-releases", "omega-releases",
]


def call(token, method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(API + path, data=data, method=method)
    req.add_header("Authorization", "Bearer " + token)
    req.add_header("Accept", "application/vnd.github+json")
    if data:
        req.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(req, timeout=30) as r:
            raw = r.read().decode() or "{}"
            return r.status, json.loads(raw)
    except urllib.error.HTTPError as e:
        raw = e.read().decode() or "{}"
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, {"message": raw}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--token-file", required=True, help="ملف فيه التوكن (سطر واحد)")
    ap.add_argument("--repos", nargs="*", default=REPOS)
    ap.add_argument("--secret-name", default="SRC_PAT")
    args = ap.parse_args()

    token = open(args.token_file).read().strip()
    try:
        from nacl import encoding, public
    except ImportError:
        sys.exit("محتاج pynacl: python3 -m pip install pynacl")

    ok, failed = [], []
    for repo in args.repos:
        status, key = call(token, "GET", f"/repos/{OWNER}/{repo}/actions/secrets/public-key")
        if status != 200 or "key" not in key:
            failed.append((repo, status, key.get("message", "")))
            print(f"[x] {repo}: GET public-key -> {status} {key.get('message','')}")
            if status == 403:
                print("    التوكن مفيهوش Secrets: Read and write — وقّف هنا واطلب توكن بالصلاحية دي.")
                break
            continue
        pk = public.PublicKey(key["key"].encode(), encoding.Base64Encoder())
        sealed = public.SealedBox(pk).encrypt(token.encode())
        body = {"encrypted_value": base64.b64encode(sealed).decode(), "key_id": key["key_id"]}
        status, res = call(token, "PUT", f"/repos/{OWNER}/{repo}/actions/secrets/{args.secret_name}", body)
        if status in (201, 204):
            ok.append(repo)
            print(f"[✓] {repo}: {args.secret_name} اتحفظ")
        else:
            failed.append((repo, status, res.get("message", "")))
            print(f"[x] {repo}: PUT -> {status} {res.get('message','')}")

    print(f"\nخلص: {len(ok)} تمام · {len(failed)} فشل")
    for r, s, m in failed:
        print(f"  - {r}: {s} {m}")
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
