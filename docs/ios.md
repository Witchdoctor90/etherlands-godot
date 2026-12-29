# The game on an iPhone

`.github/workflows/ios.yml` builds an unsigned IPA (artifact `etherlands-ipa`) with every push to main.
Whoever installs it signs it with their own Apple ID, so no Apple secrets are kept in the repository.

1. Download `etherlands-ipa` from the run's Artifacts and unzip it: inside is `etherlands.ipa`.
2. On a computer install [Sideloadly](https://sideloadly.io), plug in the iPhone, drop the IPA in, enter an Apple ID.
3. iPhone, iOS 16 or later: Settings → Privacy & Security → Developer Mode, then restart.
4. Settings → General → VPN & Device Management → trust the developer.

With a free Apple ID the signature lasts 7 days; installing again over the game keeps the save.

Ads and purchases are off on iOS: they are set up for Android and Google Play only.
