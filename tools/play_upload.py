#!/usr/bin/env python3
"""Puts a bundle on a testing track of Google Play.

Usage: play_upload.py <package> <bundle.aab> <track>; the key of the service account is
read from PLAY_SERVICE_ACCOUNT_JSON. An app never published takes only draft releases:
then the release is left as a draft, to be rolled out in the Play Console."""
import json
import os
import sys

API = "https://androidpublisher.googleapis.com"
SCOPE = "https://www.googleapis.com/auth/androidpublisher"


class Refused(Exception):
    pass


def ask(session, method, url, **more):
    answer = session.request(method, url, timeout=600, **more)
    if answer.status_code >= 400:
        try:
            words = answer.json()["error"]["message"]
        except (ValueError, KeyError, TypeError):
            words = answer.text[:500]
        raise Refused(f"{answer.status_code}: {words}")
    return answer.json()


def publish(session, package, bundle, track):
    """Returns the version code and the status the release was accepted with."""
    app = f"/androidpublisher/v3/applications/{package}/edits"
    for status in ("completed", "draft"):
        # A refused edit cannot be mended, so the draft starts a new one.
        edit = ask(session, "POST", API + app, json={})["id"]
        with open(bundle, "rb") as file:
            code = ask(session, "POST", f"{API}/upload{app}/{edit}/bundles?uploadType=media", data=file,
                       headers={"Content-Type": "application/octet-stream"})["versionCode"]
        release = {"versionCodes": [str(code)], "status": status}
        try:
            ask(session, "PUT", f"{API}{app}/{edit}/tracks/{track}", json={"track": track, "releases": [release]})
            ask(session, "POST", f"{API}{app}/{edit}:commit")
            return code, status
        except Refused as reason:
            if status == "draft" or "draft app" not in str(reason):
                raise


def main():
    from google.auth.transport.requests import AuthorizedSession
    from google.oauth2.service_account import Credentials

    package, bundle, track = sys.argv[1:4]
    if track == "production":
        sys.exit("Production is rolled out by hand in the Play Console")
    key = json.loads(os.environ["PLAY_SERVICE_ACCOUNT_JSON"])
    session = AuthorizedSession(Credentials.from_service_account_info(key, scopes=[SCOPE]))
    try:
        code, status = publish(session, package, bundle, track)
    except Refused as reason:
        sys.exit(f"Google Play refused: {reason}")
    print(f"Version {code} is on the track {track!r} as {status}")
    if status == "draft":
        print("::warning::The app is still a draft on Google Play: roll the release out in the Play Console")


if __name__ == "__main__":
    main()
