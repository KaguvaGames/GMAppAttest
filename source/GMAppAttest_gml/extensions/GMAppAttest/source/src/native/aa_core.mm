// GMAppAttest shared core: DCAppAttestService (DeviceCheck) for macOS 11+ and iOS 14+.
// Rules kept here: every callback is called exactly once (also when the request is refused at once), results that come
// after shutdown are dropped, nothing of DeviceCheck is touched on an OS that lacks it.
#import <Foundation/Foundation.h>
#import <DeviceCheck/DeviceCheck.h>
#import <CommonCrypto/CommonDigest.h>
#include <TargetConditionals.h>

#include "aa_core.h"

#include <atomic>
#include <mutex>

namespace aa
{
namespace
{
const char* kVersion = "1.0.0";
std::atomic<int> g_generation{0};   // shutdown() bumps it: answers of older requests are dropped
std::atomic<int> g_open{0};
const int kMaxOpen = 64;

std::string to_std(NSString* s)
{
    const char* c = s ? [s UTF8String] : nullptr;
    return c ? std::string(c) : std::string();
}
NSString* to_ns(std::string_view s)
{
    NSString* n = [[NSString alloc] initWithBytes:s.data() length:s.size() encoding:NSUTF8StringEncoding];
    return n ? n : @"";
}

std::string json(NSDictionary* d)
{
    NSData* data = [NSJSONSerialization dataWithJSONObject:d options:0 error:nil];
    return data ? std::string((const char*)data.bytes, data.length) : std::string("{}");
}

const char* error_text(int e)
{
    switch (e) {
        case kOk: return "Ok";
        case kUnsupported: return "App Attest is not supported on this device";
        case kInvalidArgument: return "invalid argument";
        case kInvalidKey: return "the key can't be used: make a new one with app_attest_generate_key";
        case kInvalidInput: return "the system refused the data";
        case kServerUnavailable: return "Apple's App Attest server can't be reached: try again later with the same key";
        case kSystemFailure: return "unknown system failure";
        case kBusy: return "too many requests are open";
        case kCancelled: return "cancelled";
        default: return "unknown error";
    }
}

int map_error(NSError* err)
{
    if (!err) return kUnknown;
    if ([err.domain isEqualToString:DCErrorDomain]) {
        switch (err.code) {
            case DCErrorUnknownSystemFailure: return kSystemFailure;
            case DCErrorFeatureUnsupported: return kUnsupported;
            case DCErrorInvalidInput: return kInvalidInput;
            case DCErrorInvalidKey: return kInvalidKey;
            case DCErrorServerUnavailable: return kServerUnavailable;
            default: return kUnknown;
        }
    }
    return kUnknown;
}

struct Request
{
    const char* op;
    std::string key_id;
    std::string hash_b64;
};

// One answer, at most once per callback. Called from DeviceCheck's queue or the game thread: GMFunction::call is
// thread-safe and the runner delivers it on the game thread a frame later.
void answer(const gm::wire::GMFunction& cb, int generation, const Request& r, int error, NSString* key_id, NSData* data,
            NSError* err, bool counted)
{
    if (counted) g_open.fetch_sub(1);
    if (generation != g_generation.load()) return;   // shut down meanwhile: GML answered it as Cancelled
    NSMutableDictionary* d = [NSMutableDictionary dictionary];
    d[@"success"] = @(error == kOk);
    d[@"error"] = @(error);
    NSString* msg = to_ns(error_text(error));
    if (err && error != kOk) msg = [NSString stringWithFormat:@"%@ (%@ %ld: %@)", msg, err.domain, (long)err.code, (err.localizedDescription ? err.localizedDescription : @"")];
    d[@"message"] = msg;
    d[@"operation"] = to_ns(r.op);
    d[@"key_id"] = key_id ? key_id : to_ns(r.key_id);
    d[@"data"] = data ? [data base64EncodedStringWithOptions:0] : @"";
    d[@"client_data_hash"] = to_ns(r.hash_b64);
    d[@"platform_code"] = @(err ? (long)err.code : 0);
    d[@"platform_domain"] = err ? err.domain : @"";
    cb.call(json(d));
}

DCAppAttestService* service() API_AVAILABLE(macos(11.0), ios(14.0))
{
    return [DCAppAttestService sharedService];
}

bool supported()
{
    if (@available(macOS 11.0, iOS 14.0, *)) {
        if (NSClassFromString(@"DCAppAttestService") == nil) return false;
        return service().isSupported;
    }
    return false;
}

// "" = ok; else the reason, and the callback has been answered already
std::string begin(const gm::wire::GMFunction& cb, const Request& r, std::string_view key_id, std::string_view hash_b64,
                  bool need_key, NSData** hash_out)
{
    const int gen = g_generation.load();
    auto refuse = [&](int e, const char* why) {
        answer(cb, gen, r, e, nil, nil, nil, false);
        return std::string(why);
    };
    if (!cb) return "no callback";
    if (need_key) {
        if (key_id.empty() || key_id.size() > 128) return refuse(kInvalidArgument, "the key id is empty or longer than 128 characters");
        for (char c : key_id)
            if (!(isalnum((unsigned char)c) || c == '+' || c == '/' || c == '=' || c == '-' || c == '_'))
                return refuse(kInvalidArgument, "the key id is not base64");
        if (hash_b64.empty() || hash_b64.size() > 2000) return refuse(kInvalidArgument, "the client data hash is empty or too long");
        NSData* h = [[NSData alloc] initWithBase64EncodedString:to_ns(hash_b64) options:0];
        if (!h || h.length == 0 || h.length > 1024) return refuse(kInvalidArgument, "the client data hash is not base64 of 1 to 1024 bytes");
        *hash_out = h;
    }
    if (!supported()) return refuse(kUnsupported, "App Attest is not supported here");
    if (g_open.fetch_add(1) >= kMaxOpen) {
        g_open.fetch_sub(1);
        return refuse(kBusy, "too many requests are open");
    }
    return std::string();
}
} // namespace

std::string info_json()
{
    NSOperatingSystemVersion v = [[NSProcessInfo processInfo] operatingSystemVersion];
    NSMutableDictionary* d = [NSMutableDictionary dictionary];
#if TARGET_OS_IPHONE
    d[@"os"] = @"ios";
#else
    d[@"os"] = @"macos";
#endif
    d[@"os_version"] = [NSString stringWithFormat:@"%ld.%ld.%ld", (long)v.majorVersion, (long)v.minorVersion, (long)v.patchVersion];
    d[@"simulator"] = @(TARGET_OS_SIMULATOR != 0);
    BOOL framework = NO;
    if (@available(macOS 11.0, iOS 14.0, *)) framework = NSClassFromString(@"DCAppAttestService") != nil;
    d[@"framework"] = @(framework);
    d[@"supported"] = @(supported());
    d[@"native_version"] = to_ns(kVersion);
    return json(d);
}

std::string generate_key(const gm::wire::GMFunction& cb)
{
    Request r{"generate_key", "", ""};
    std::string why = begin(cb, r, {}, {}, false, nullptr);
    if (!why.empty()) return why;
    const int gen = g_generation.load();
    if (@available(macOS 11.0, iOS 14.0, *)) {
        gm::wire::GMFunction keep = cb;
        [service() generateKeyWithCompletionHandler:^(NSString* keyId, NSError* error) {
            if (keyId.length && !error) answer(keep, gen, r, kOk, keyId, nil, nil, true);
            else answer(keep, gen, r, error ? map_error(error) : kUnknown, nil, nil, error, true);
        }];
    }
    return std::string();
}

static std::string sign_request(const char* op, std::string_view key_id, std::string_view hash_b64, const gm::wire::GMFunction& cb, bool attest)
{
    Request r{op, std::string(key_id), std::string(hash_b64)};
    NSData* hash = nil;
    std::string why = begin(cb, r, key_id, hash_b64, true, &hash);
    if (!why.empty()) return why;
    const int gen = g_generation.load();
    if (@available(macOS 11.0, iOS 14.0, *)) {
        gm::wire::GMFunction keep = cb;
        NSString* kid = to_ns(key_id);
        void (^done)(NSData*, NSError*) = ^(NSData* obj, NSError* error) {
            if (obj.length && !error) answer(keep, gen, r, kOk, nil, obj, nil, true);
            else answer(keep, gen, r, error ? map_error(error) : kUnknown, nil, nil, error, true);
        };
        if (attest) [service() attestKey:kid clientDataHash:hash completionHandler:done];
        else [service() generateAssertion:kid clientDataHash:hash completionHandler:done];
    }
    return std::string();
}

std::string attest_key(std::string_view key_id, std::string_view hash_b64, const gm::wire::GMFunction& cb)
{
    return sign_request("attest_key", key_id, hash_b64, cb, true);
}

std::string generate_assertion(std::string_view key_id, std::string_view hash_b64, const gm::wire::GMFunction& cb)
{
    return sign_request("generate_assertion", key_id, hash_b64, cb, false);
}

std::string sha256_b64(std::string_view text)
{
    unsigned char md[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(text.data(), (CC_LONG)text.size(), md);
    return to_std([[NSData dataWithBytes:md length:sizeof md] base64EncodedStringWithOptions:0]);
}

void shutdown() { g_generation.fetch_add(1); }
} // namespace aa
