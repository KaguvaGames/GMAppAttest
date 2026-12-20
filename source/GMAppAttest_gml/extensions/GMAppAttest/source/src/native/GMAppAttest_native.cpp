// GMAppAttest macOS entry points: each one forwards to the shared core (aa_core.mm).
#include "native/GMAppAttestInternal_native.h"

#include "GMAppAttest_native.h"
#include "aa_core.h"

using namespace gm::wire;

std::string __app_attest_native_info() { return aa::info_json(); }
std::string __app_attest_native_generate_key(const GMFunction& callback) { return aa::generate_key(callback); }
std::string __app_attest_native_attest_key(std::string_view key_id, std::string_view client_data_hash, const GMFunction& callback)
{
    return aa::attest_key(key_id, client_data_hash, callback);
}
std::string __app_attest_native_generate_assertion(std::string_view key_id, std::string_view client_data_hash, const GMFunction& callback)
{
    return aa::generate_assertion(key_id, client_data_hash, callback);
}
std::string __app_attest_native_sha256(std::string_view text) { return aa::sha256_b64(text); }
void __app_attest_native_shutdown() { aa::shutdown(); }
