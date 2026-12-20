{
  "$GMExtension": "",
  "%Name": "GMAppAttest",
  "androidactivityinject": null,
  "androidclassname": "",
  "androidcodeinjection": "",
  "androidinject": null,
  "androidmanifestinject": null,
  "androidPermissions": [],
  "androidProps": false,
  "androidsourcedir": "",
  "author": "Kaguva Games",
  "classname": "GMAppAttest",
  "copyToTargets": 6,
  "description": "For use with Apple's App Attest service (DeviceCheck): device keys, attestation and assertions on iOS and macOS. Not made or endorsed by Apple.",
  "exportToGame": true,
  "extensionVersion": "1.0.0",
  "files": [
    {
      "$GMExtensionFile": "v1",
      "%Name": "",
      "constants": [],
      "copyToTargets": 6,
      "filename": "GMAppAttest.ext",
      "final": "",
      "functions": [
        {
          "$GMExtensionFunction": "",
          "%Name": "__app_attest_native_info",
          "argCount": 0,
          "args": [],
          "documentation": "@returns {String}",
          "externalName": "__EXT_NATIVE____app_attest_native_info",
          "help": "",
          "hidden": false,
          "kind": 4,
          "name": "__app_attest_native_info",
          "resourceType": "GMExtensionFunction",
          "resourceVersion": "2.0",
          "returnType": 1
        },
        {
          "$GMExtensionFunction": "",
          "%Name": "____app_attest_native_generate_key",
          "argCount": 2,
          "args": [
            1,
            2
          ],
          "documentation": "@param {Pointer} _arg_buffer\n@param {Real} _arg_buffer_length\n@returns {String}",
          "externalName": "__EXT_NATIVE____app_attest_native_generate_key",
          "help": "",
          "hidden": true,
          "kind": 4,
          "name": "____app_attest_native_generate_key",
          "resourceType": "GMExtensionFunction",
          "resourceVersion": "2.0",
          "returnType": 1
        },
        {
          "$GMExtensionFunction": "",
          "%Name": "____app_attest_native_attest_key",
          "argCount": 2,
          "args": [
            1,
            2
          ],
          "documentation": "@param {Pointer} _arg_buffer\n@param {Real} _arg_buffer_length\n@returns {String}",
          "externalName": "__EXT_NATIVE____app_attest_native_attest_key",
          "help": "",
          "hidden": true,
          "kind": 4,
          "name": "____app_attest_native_attest_key",
          "resourceType": "GMExtensionFunction",
          "resourceVersion": "2.0",
          "returnType": 1
        },
        {
          "$GMExtensionFunction": "",
          "%Name": "____app_attest_native_generate_assertion",
          "argCount": 2,
          "args": [
            1,
            2
          ],
          "documentation": "@param {Pointer} _arg_buffer\n@param {Real} _arg_buffer_length\n@returns {String}",
          "externalName": "__EXT_NATIVE____app_attest_native_generate_assertion",
          "help": "",
          "hidden": true,
          "kind": 4,
          "name": "____app_attest_native_generate_assertion",
          "resourceType": "GMExtensionFunction",
          "resourceVersion": "2.0",
          "returnType": 1
        },
        {
          "$GMExtensionFunction": "",
          "%Name": "__app_attest_native_sha256",
          "argCount": 1,
          "args": [
            1
          ],
          "documentation": "@param {String} text\n@returns {String}",
          "externalName": "__EXT_NATIVE____app_attest_native_sha256",
          "help": "",
          "hidden": false,
          "kind": 4,
          "name": "__app_attest_native_sha256",
          "resourceType": "GMExtensionFunction",
          "resourceVersion": "2.0",
          "returnType": 1
        },
        {
          "$GMExtensionFunction": "",
          "%Name": "__app_attest_native_shutdown",
          "argCount": 0,
          "args": [],
          "documentation": "@returns {Real}",
          "externalName": "__EXT_NATIVE____app_attest_native_shutdown",
          "help": "",
          "hidden": false,
          "kind": 4,
          "name": "__app_attest_native_shutdown",
          "resourceType": "GMExtensionFunction",
          "resourceVersion": "2.0",
          "returnType": 2
        },
        {
          "$GMExtensionFunction": "",
          "%Name": "__GMAppAttest_invocation_handler",
          "argCount": 2,
          "args": [
            1,
            2
          ],
          "documentation": "@param {Pointer} _buffer_ptr\n@param {Real} _buffer_size",
          "externalName": "__EXT_NATIVE__GMAppAttest_invocation_handler",
          "help": "",
          "hidden": true,
          "kind": 4,
          "name": "__GMAppAttest_invocation_handler",
          "resourceType": "GMExtensionFunction",
          "resourceVersion": "2.0",
          "returnType": 2
        }
      ],
      "init": "",
      "kind": 4,
      "name": "",
      "origname": "",
      "ProxyFiles": [
        {
          "$GMProxyFile": "",
          "%Name": "libGMAppAttest.dylib",
          "name": "libGMAppAttest.dylib",
          "resourceType": "GMProxyFile",
          "resourceVersion": "2.0",
          "TargetMask": 1
        }
      ],
      "resourceType": "GMExtensionFile",
      "resourceVersion": "2.0",
      "uncompress": false,
      "usesRunnerInterface": false
    }
  ],
  "gradleinject": null,
  "hasConvertedCodeInjection": true,
  "helpfile": "",
  "HTML5CodeInjection": "",
  "html5Props": false,
  "IncludedResources": [],
  "installdir": "",
  "iosCocoaPodDependencies": "",
  "iosCocoaPods": "",
  "ioscodeinjection": "\r\n<YYIosEntitlements>\r\n<toExpand condition='${YYEXTOPT_GMAppAttest_IOSWriteEnvironment}'>\r\n<key>com.apple.developer.devicecheck.appattest-environment</key>\r\n<string>${YYEXTOPT_GMAppAttest_IOSEnvironment}</string>\r\n</toExpand>\r\n</YYIosEntitlements>\r\n",
  "iosdelegatename": "",
  "iosplistinject": "",
  "iosProps": true,
  "iosSystemFrameworkEntries": [
    {
      "$GMExtensionFrameworkEntry": "",
      "%Name": "DeviceCheck.framework",
      "embed": 0,
      "name": "DeviceCheck.framework",
      "resourceType": "GMExtensionFrameworkEntry",
      "resourceVersion": "2.0",
      "weakReference": false
    }
  ],
  "iosThirdPartyFrameworkEntries": [
    {
      "$GMExtensionFrameworkEntry": "",
      "%Name": "GMAppAttest.xcframework",
      "embed": 0,
      "name": "GMAppAttest.xcframework",
      "resourceType": "GMExtensionFrameworkEntry",
      "resourceVersion": "2.0",
      "weakReference": false
    }
  ],
  "license": "",
  "maccompilerflags": "",
  "maclinkerflags": "",
  "macsourcedir": "",
  "name": "GMAppAttest",
  "options": [
    {
      "$GMExtensionOption": "",
      "%Name": "__label_ios",
      "defaultValue": "",
      "description": "",
      "displayName": "IOS",
      "exportToINI": false,
      "extensionId": null,
      "guid": "c3ac82d6-4afb-5fb1-a104-94cb041a3c40",
      "hidden": false,
      "listItems": [],
      "name": "__label_ios",
      "optType": 5,
      "resourceType": "GMExtensionOption",
      "resourceVersion": "2.0"
    },
    {
      "$GMExtensionOption": "",
      "%Name": "IOSWriteEnvironment",
      "defaultValue": "False",
      "description": "Adds com.apple.developer.devicecheck.appattest-environment to the game's entitlements. Needs the App Attest capability on your App ID (developer.apple.com) and a provisioning profile made after you turned it on. Off: builds you install yourself use Apple's sandbox (development) servers; TestFlight and App Store builds always use production.",
      "displayName": "Write the App Attest environment entitlement",
      "exportToINI": false,
      "extensionId": null,
      "guid": "3e6997e7-bc83-5d88-9b32-aa1c1a333bb7",
      "hidden": false,
      "listItems": [],
      "name": "IOSWriteEnvironment",
      "optType": 0,
      "resourceType": "GMExtensionOption",
      "resourceVersion": "2.0"
    },
    {
      "$GMExtensionOption": "",
      "%Name": "IOSEnvironment",
      "defaultValue": "development",
      "description": "development: Apple's sandbox servers, for testing. production: the real servers, also for a build you install yourself.",
      "displayName": "Environment",
      "exportToINI": false,
      "extensionId": null,
      "guid": "90d1a423-3c3c-5108-ab39-5ed584a26437",
      "hidden": false,
      "listItems": [
        "development",
        "production"
      ],
      "name": "IOSEnvironment",
      "optType": 6,
      "resourceType": "GMExtensionOption",
      "resourceVersion": "2.0"
    }
  ],
  "optionsFile": "options.json",
  "packageId": "",
  "parent": {
    "name": "GMAppAttest",
    "path": "folders/GMAppAttest.yy"
  },
  "productId": "",
  "resourceType": "GMExtension",
  "resourceVersion": "2.0",
  "sourcedir": "",
  "supportedTargets": -1,
  "tvosclassname": null,
  "tvosCocoaPodDependencies": "",
  "tvosCocoaPods": "",
  "tvoscodeinjection": "",
  "tvosdelegatename": null,
  "tvosmaccompilerflags": "",
  "tvosmaclinkerflags": "",
  "tvosplistinject": null,
  "tvosProps": false,
  "tvosSystemFrameworkEntries": [],
  "tvosThirdPartyFrameworkEntries": []
}
