# Release to Google Play

A push to the branch `release` runs `.github/workflows/play.yml`: tests, a signed bundle (AAB) without the
trainer, and the internal testing track. Production is always rolled out by hand in the Play Console.

    git push origin main:release

The version code is 100 + the number of the run. The visible version is `version/name` in `export_presets.cfg`.

## Once

1. Create the upload key and keep a copy outside the repository. Both passwords must be the same:

       keytool -genkeypair -v -keystore etherlands-upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000

2. Create the app `com.witchdoctor90.etherlands` in the Play Console, with Play App Signing on.
3. GitHub, Settings > Environments: create `google-play`, allow only the branch `release`, and add the secrets:
   - `PLAY_KEYSTORE_BASE64`: the file as one line (`base64 -w0 etherlands-upload.jks`)
   - `PLAY_KEYSTORE_PASSWORD`
   - `PLAY_KEY_ALIAS`: `upload`
4. Push to `release`. With no service account yet, the run only builds: take `etherlands-aab` from its artifacts
   and upload it by hand to internal testing. The first bundle has to go this way.
5. Google Cloud: enable the Google Play Android Developer API, create a service account and a JSON key for it.
   Play Console, Users and permissions: invite its address, for this app only, with the right to release to testing tracks.
6. Add the secret `PLAY_SERVICE_ACCOUNT_JSON`: the whole JSON file. From now on every push to `release` is uploaded.

While the app is a draft in the Play Console, the release arrives as a draft too and is rolled out there by hand.
