// GMAppAttest shared core (macOS and iOS): DCAppAttestService behind plain C++ functions. The entry points
// (GMAppAttest_native.cpp on macOS, ios/GMAppAttest_ios.mm on iOS) forward here.
#pragma once

#include "core/GMExtWire.h"

#include <string>
#include <string_view>

namespace aa
{
// The same numbers as the GML enum AppAttestError
enum Error : int
{
    kOk = 0,
    kUnsupported = -1,       // no App Attest here (simulator, old OS, Mac without the Secure Enclave, other platform)
    kInvalidArgument = -2,   // empty / too long / not base64 key id or client data hash
    kInvalidKey = -3,        // DCErrorInvalidKey: the key can't be used (unknown id, attested already, reinstall): make a new one
    kInvalidInput = -4,      // DCErrorInvalidInput: the system refused the data
    kServerUnavailable = -5, // DCErrorServerUnavailable: Apple's server can't be reached: try again later with the same key
    kSystemFailure = -6,     // DCErrorUnknownSystemFailure
    kBusy = -7,              // too many requests are open (GML refuses before this)
    kCancelled = -8,         // app_attest_shutdown / cancel before the answer came
    kUnknown = -99
};

std::string info_json();
std::string generate_key(const gm::wire::GMFunction& cb);
std::string attest_key(std::string_view key_id, std::string_view hash_b64, const gm::wire::GMFunction& cb);
std::string generate_assertion(std::string_view key_id, std::string_view hash_b64, const gm::wire::GMFunction& cb);
std::string sha256_b64(std::string_view text);
void shutdown();
} // namespace aa
