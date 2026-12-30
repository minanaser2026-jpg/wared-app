#!/usr/bin/env python3
"""يطبق قوالب البريد العربية على مشروع فايربيز wared-3be7d عبر Identity Toolkit Admin API.

الاستخدام (من Cloud Shell المسجل عليه المشروع):
    python3 docs/email-templates/apply_templates.py            # يطبق القوالب فقط
    python3 docs/email-templates/apply_templates.py --show     # يعرض الحالة فقط
    python3 docs/email-templates/apply_templates.py --callback https://remixofficial.online/auth/action
"""
import json, os, subprocess, sys, urllib.error, urllib.request

PROJECT = "wared-3be7d"
HERE = os.path.dirname(os.path.abspath(__file__))
API = "https://identitytoolkit.googleapis.com/v2/projects/%s/config" % PROJECT


def token():
    return subprocess.check_output(["gcloud", "auth", "print-access-token"]).decode().strip()


def call(method, mask=None, payload=None):
    url = API + (("?updateMask=" + mask) if mask else "")
    data = json.dumps(payload, ensure_ascii=False).encode("utf-8") if payload is not None else None
    req = urllib.request.Request(url, data=data, method=method, headers={
        "Authorization": "Bearer " + token(),
        "x-goog-user-project": PROJECT,
        "Content-Type": "application/json; charset=utf-8",
    })
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read().decode("utf-8"))
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read().decode("utf-8") or "{}")


def show(cfg):
    se = cfg.get("notification", {}).get("sendEmail", {})
    print("callbackUri:", se.get("callbackUri"))
    for key in ("verifyEmailTemplate", "resetPasswordTemplate"):
        t = se.get(key, {})
        print("--", key, "| sender:", t.get("senderDisplayName"), "| from:", t.get("senderLocalPart"),
              "| subject:", t.get("subject"), "| format:", t.get("bodyFormat"), "| body chars:", len(t.get("body", "")))


def apply_template(field, html_file, subject):
    body = open(os.path.join(HERE, html_file), encoding="utf-8").read()
    payload = {"notification": {"sendEmail": {field: {
        "senderDisplayName": "وارد ون",
        "senderLocalPart": "noreply",
        "subject": subject,
        "body": body,
        "bodyFormat": "HTML",
    }}}}
    status, resp = call("PATCH", "notification.sendEmail." + field, payload)
    if status == 200:
        t = resp["notification"]["sendEmail"][field]
        print(field, "OK", status, "| subject:", t.get("subject"), "| body chars:", len(t.get("body", "")),
              "| format:", t.get("bodyFormat"), "| from:", t.get("senderLocalPart"))
    else:
        print(field, "FAIL", status, json.dumps(resp, ensure_ascii=False)[:400])
    return status == 200


def main():
    args = sys.argv[1:]
    if "--show" in args:
        print(call("GET")[0]); return
    ok = True
    ok &= apply_template("verifyEmailTemplate", "ar-verification.html", "تأكيد بريدك الإلكتروني في وارد ون")
    ok &= apply_template("resetPasswordTemplate", "ar-password-reset.html", "إعادة تعيين كلمة المرور في وارد ون")
    if "--callback" in args:
        uri = args[args.index("--callback") + 1]
        status, resp = call("PATCH", "notification.sendEmail.callbackUri",
                            {"notification": {"sendEmail": {"callbackUri": uri}}})
        print("callbackUri", status, resp.get("notification", {}).get("sendEmail", {}).get("callbackUri"))
    print("ALL_OK" if ok else "SOME_FAILED")


if __name__ == "__main__":
    main()
