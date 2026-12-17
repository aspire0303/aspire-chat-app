import glob
import sys

files = glob.glob("android/app/build.gradle.kts") + glob.glob("android/app/build.gradle")
if not files:
    print("No Android build.gradle found.")
    sys.exit(1)
path = files[0]
text = open(path, encoding="utf-8").read()

rules = "\n".join([
    "-dontwarn com.google.mlkit.vision.text.chinese.**",
    "-dontwarn com.google.mlkit.vision.text.devanagari.**",
    "-dontwarn com.google.mlkit.vision.text.japanese.**",
    "-dontwarn com.google.mlkit.vision.text.korean.**",
    "",
])
open("android/app/proguard-rules.pro", "w", encoding="utf-8").write(rules)

if "proguard-rules.pro" in text:
    print("Build file already points to proguard-rules.pro")
    sys.exit(0)

if path.endswith(".kts"):
    old = 'signingConfig = signingConfigs.getByName("release")'
    new = old + '\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")'
else:
    old = "signingConfig signingConfigs.release"
    new = old + "\n            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'"

if text.count(old) != 1:
    print("Could not find the release signing line. The build file above is what was found.")
    print(text)
    sys.exit(1)
open(path, "w", encoding="utf-8").write(text.replace(old, new))
print("Release build now keeps the ML Kit optional classes quiet (" + path + ")")
