"""Writes extensions/GMAppAttest/GMAppAttest.yy: the files per platform, the options and what they put into the iOS
entitlements. The function list is extgen's: it is kept as it is.
Run after every extgen run (tools/extgen_on_mac.sh does) and when the options change:  python tools/make_ext_yy.py"""
import json, os, re, sys, uuid
sys.dont_write_bytecode = True

N = "GMAppAttest"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
YY = os.path.join(ROOT, "source", N + "_gml", "extensions", N, N + ".yy")
MAC, IOS = 2, 4
APPLE = MAC | IOS       # nothing goes into a Windows, Linux, Android or web build: GML answers "not supported" there

old = {}
if os.path.exists(YY):
    old = json.loads(re.sub(r",(\s*[}\]])", r"\1", open(YY, encoding="utf-8").read()))
funcs = next((f["functions"] for f in old.get("files", []) if f["filename"] == N + ".ext"), [])

BOOL, STRING, LABEL, LIST = 0, 2, 5, 6


def opt(name, kind, default, display, desc="", items=()):
    return {"$GMExtensionOption": "", "%Name": name, "defaultValue": default, "description": desc, "displayName": display,
            "exportToINI": False, "extensionId": None, "guid": str(uuid.uuid5(uuid.NAMESPACE_URL, "gmappattest-option-" + name)),
            "hidden": False, "listItems": list(items), "name": name, "optType": kind, "resourceType": "GMExtensionOption",
            "resourceVersion": "2.0"}


def label(name, text):
    return opt("__label_" + name, LABEL, "", text)


options = [
    label("ios", "IOS"),
    opt("IOSWriteEnvironment", BOOL, "False", "Write the App Attest environment entitlement",
        "Adds com.apple.developer.devicecheck.appattest-environment to the game's entitlements. Needs the App Attest capability "
        "on your App ID (developer.apple.com) and a provisioning profile made after you turned it on. Off: builds you install "
        "yourself use Apple's sandbox (development) servers; TestFlight and App Store builds always use production."),
    opt("IOSEnvironment", LIST, "development", "Environment",
        "development: Apple's sandbox servers, for testing. production: the real servers, also for a build you install yourself.",
        ("development", "production")),
]
O = "${YYEXTOPT_" + N + "_"


def when(option, text):
    return f"<toExpand condition='{O}{option}}}'>\n{text}\n</toExpand>\n"


ios = f"""
<YYIosEntitlements>
{when("IOSWriteEnvironment", f"<key>com.apple.developer.devicecheck.appattest-environment</key>{chr(10)}<string>{O}IOSEnvironment}}</string>")}</YYIosEntitlements>
"""


def fw(name, weak=False):
    return {"$GMExtensionFrameworkEntry": "", "%Name": name, "embed": 0, "name": name, "resourceType": "GMExtensionFrameworkEntry",
            "resourceVersion": "2.0", "weakReference": weak}


def proxy(name, mask):
    return {"$GMProxyFile": "", "%Name": name, "name": name, "resourceType": "GMProxyFile", "resourceVersion": "2.0", "TargetMask": mask}


d = {
    "$GMExtension": "", "%Name": N, "androidactivityinject": None, "androidclassname": "",
    "androidcodeinjection": "", "androidinject": None, "androidmanifestinject": None,
    "androidPermissions": [], "androidProps": False,
    "androidsourcedir": "", "author": "Kaguva Games", "classname": N, "copyToTargets": APPLE,
    "description": "For use with Apple's App Attest service (DeviceCheck): device keys, attestation and assertions on iOS and macOS. "
                   "Not made or endorsed by Apple.",
    "exportToGame": True, "extensionVersion": "1.0.0",
    "files": [{"$GMExtensionFile": "v1", "%Name": "", "constants": [], "copyToTargets": APPLE, "filename": N + ".ext", "final": "",
               "functions": funcs, "init": "", "kind": 4, "name": "", "origname": "",
               "ProxyFiles": [proxy("lib" + N + ".dylib", 1)],
               "resourceType": "GMExtensionFile", "resourceVersion": "2.0", "uncompress": False, "usesRunnerInterface": False}],
    "gradleinject": None, "hasConvertedCodeInjection": True, "helpfile": "", "HTML5CodeInjection": "", "html5Props": False,
    "IncludedResources": [], "installdir": "", "iosCocoaPodDependencies": "", "iosCocoaPods": "",
    "ioscodeinjection": ios.replace("\n", "\r\n"), "iosdelegatename": "", "iosplistinject": "", "iosProps": True,
    "iosSystemFrameworkEntries": [fw("DeviceCheck.framework")],
    "iosThirdPartyFrameworkEntries": [fw(N + ".xcframework")],
    "license": "", "maccompilerflags": "", "maclinkerflags": "", "macsourcedir": "", "name": N, "options": options,
    "optionsFile": "options.json", "packageId": "", "parent": {"name": N, "path": "folders/" + N + ".yy"}, "productId": "",
    "resourceType": "GMExtension", "resourceVersion": "2.0", "sourcedir": "", "supportedTargets": -1, "tvosclassname": None,
    "tvosCocoaPodDependencies": "", "tvosCocoaPods": "", "tvoscodeinjection": "", "tvosdelegatename": None,
    "tvosmaccompilerflags": "", "tvosmaclinkerflags": "", "tvosplistinject": None, "tvosProps": False,
    "tvosSystemFrameworkEntries": [], "tvosThirdPartyFrameworkEntries": [],
}
with open(YY, "w", encoding="utf-8", newline="\n") as f:
    json.dump(d, f, indent=2)
    f.write("\n")
print("wrote", YY, len(funcs), "functions", len(options), "options")
