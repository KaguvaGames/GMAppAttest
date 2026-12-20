// ##### extgen :: Auto-generated file do not edit!! #####

#include "GMAppAttestInternal_native.h"
#include "GMAppAttestInternal_exports.h"

using namespace gm_structs;
using namespace gm::wire::codec;

static gm::runtime::DispatchQueue __dispatch_queue;

// Internal function used for fetching dispatched function calls to GML
GMEXPORT double __EXT_NATIVE__GMAppAttest_invocation_handler(char* __ret_buffer, double __ret_buffer_length)
{
    gm::byteio::BufferWriter __bw{ __ret_buffer, static_cast<size_t>(__ret_buffer_length) };
    return __dispatch_queue.fetch(__bw);
}

GMEXPORT char* __EXT_NATIVE____app_attest_native_info()
{
    static std::string __result;
    __result = __app_attest_native_info();
    return (char*)__result.c_str();
}

GMEXPORT char* __EXT_NATIVE____app_attest_native_generate_key(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: callback, type: Function
    gm::wire::GMFunction callback = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    static std::string __result;
    __result = __app_attest_native_generate_key(callback);
    return (char*)__result.c_str();
}

GMEXPORT char* __EXT_NATIVE____app_attest_native_attest_key(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: key_id, type: String
    std::string_view key_id = gm::wire::codec::readValue<std::string_view>(__br);

    // field: client_data_hash, type: String
    std::string_view client_data_hash = gm::wire::codec::readValue<std::string_view>(__br);

    // field: callback, type: Function
    gm::wire::GMFunction callback = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    static std::string __result;
    __result = __app_attest_native_attest_key(key_id, client_data_hash, callback);
    return (char*)__result.c_str();
}

GMEXPORT char* __EXT_NATIVE____app_attest_native_generate_assertion(char* __arg_buffer, double __arg_buffer_length)
{
    gm::byteio::BufferReader __br{__arg_buffer, static_cast<size_t>(__arg_buffer_length)};

    // field: key_id, type: String
    std::string_view key_id = gm::wire::codec::readValue<std::string_view>(__br);

    // field: client_data_hash, type: String
    std::string_view client_data_hash = gm::wire::codec::readValue<std::string_view>(__br);

    // field: callback, type: Function
    gm::wire::GMFunction callback = gm::wire::codec::readFunction(__br, &__dispatch_queue);

    static std::string __result;
    __result = __app_attest_native_generate_assertion(key_id, client_data_hash, callback);
    return (char*)__result.c_str();
}

GMEXPORT char* __EXT_NATIVE____app_attest_native_sha256(char* text)
{
    static std::string __result;
    __result = __app_attest_native_sha256(text);
    return (char*)__result.c_str();
}

GMEXPORT double __EXT_NATIVE____app_attest_native_shutdown()
{
    __app_attest_native_shutdown();
    return 0;
}

