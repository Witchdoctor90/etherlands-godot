# Neon Dungeon

Mobile roguelite (Godot 4.8, GDScript). Stage 1: project skeleton, pack assets, test purchase and test ad.

## Run on PC
Open `project.godot` in Godot 4.8 and press F5. Purchases and ads do nothing on PC.

## Run on an Android phone
1. Godot: Editor > Editor Settings > Export > Android: set the Java SDK (JDK 17) and Android SDK paths.
2. Project > Install Android Build Template.
3. Enable USB debugging on the phone, connect it and press the Android "one-click deploy" button.

Test ads use Google's public test ids. A test purchase needs the app (`com.witchdoctor90.neondungeon`)
uploaded to a Google Play internal testing track, an in-app product `gems_80` and a licence tester account.

Asset terms: `assets/LICENSE.txt`.
