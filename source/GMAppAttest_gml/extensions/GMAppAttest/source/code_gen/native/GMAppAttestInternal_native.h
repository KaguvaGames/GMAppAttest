// ##### extgen :: Auto-generated file do not edit!! #####

#pragma once
#include <cstdint>
#include <string_view>
#include <vector>
#include <array>
#include <optional>
#include "core/GMExtWire.h"

namespace gm_consts
{
}


namespace gm_enums
{
}


namespace gm_structs
{

}

namespace gm::wire::codec
{
}

namespace gm::wire::details
{
}

std::string __app_attest_native_info();
std::string __app_attest_native_generate_key(const gm::wire::GMFunction& callback);
std::string __app_attest_native_attest_key(std::string_view key_id, std::string_view client_data_hash, const gm::wire::GMFunction& callback);
std::string __app_attest_native_generate_assertion(std::string_view key_id, std::string_view client_data_hash, const gm::wire::GMFunction& callback);
std::string __app_attest_native_sha256(std::string_view text);
void __app_attest_native_shutdown();
