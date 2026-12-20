// ##### extgen :: Auto-generated file do not edit!! #####

// #####################################################################
// # Macros
// #####################################################################

// #####################################################################
// # Enums
// #####################################################################

// #####################################################################
// # Constructors
// #####################################################################

// #####################################################################
// # Codecs
// #####################################################################

// #####################################################################
// # Functions
// #####################################################################

// Skipping function __app_attest_native_info (no wrapper is required)


/**
 * @param {Function} _callback
 * @returns {String}
 */
function __app_attest_native_generate_key(_callback)
{
    var __available__ = __GMAppAttest_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMAppAttest_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _callback, type: Function
    if (!is_callable(_callback)) show_error($"{_GMFUNCTION_} :: _callback expected callable type", true);
    var _callback_handle = __ext_core_function_register(_callback, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _callback_handle);

    var __return_value__ = ____app_attest_native_generate_key(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

/**
 * @param {String} _key_id
 * @param {String} _client_data_hash
 * @param {Function} _callback
 * @returns {String}
 */
function __app_attest_native_attest_key(_key_id, _client_data_hash, _callback)
{
    var __available__ = __GMAppAttest_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMAppAttest_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _key_id, type: String
    if (!is_string(_key_id)) show_error($"{_GMFUNCTION_} :: _key_id expected string", true);
    buffer_write(__args_buffer__, buffer_u32, string_byte_length(_key_id));
    buffer_write(__args_buffer__, buffer_string, _key_id);

    // param: _client_data_hash, type: String
    if (!is_string(_client_data_hash)) show_error($"{_GMFUNCTION_} :: _client_data_hash expected string", true);
    buffer_write(__args_buffer__, buffer_u32, string_byte_length(_client_data_hash));
    buffer_write(__args_buffer__, buffer_string, _client_data_hash);

    // param: _callback, type: Function
    if (!is_callable(_callback)) show_error($"{_GMFUNCTION_} :: _callback expected callable type", true);
    var _callback_handle = __ext_core_function_register(_callback, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _callback_handle);

    var __return_value__ = ____app_attest_native_attest_key(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

/**
 * @param {String} _key_id
 * @param {String} _client_data_hash
 * @param {Function} _callback
 * @returns {String}
 */
function __app_attest_native_generate_assertion(_key_id, _client_data_hash, _callback)
{
    var __available__ = __GMAppAttest_is_available();
    if (!__available__) return;

    var __dispatcher__ = __GMAppAttest_get_dispatcher();

    var __args_buffer__ = __ext_core_get_args_buffer();

    // param: _key_id, type: String
    if (!is_string(_key_id)) show_error($"{_GMFUNCTION_} :: _key_id expected string", true);
    buffer_write(__args_buffer__, buffer_u32, string_byte_length(_key_id));
    buffer_write(__args_buffer__, buffer_string, _key_id);

    // param: _client_data_hash, type: String
    if (!is_string(_client_data_hash)) show_error($"{_GMFUNCTION_} :: _client_data_hash expected string", true);
    buffer_write(__args_buffer__, buffer_u32, string_byte_length(_client_data_hash));
    buffer_write(__args_buffer__, buffer_string, _client_data_hash);

    // param: _callback, type: Function
    if (!is_callable(_callback)) show_error($"{_GMFUNCTION_} :: _callback expected callable type", true);
    var _callback_handle = __ext_core_function_register(_callback, __dispatcher__);
    buffer_write(__args_buffer__, buffer_u64, _callback_handle);

    var __return_value__ = ____app_attest_native_generate_assertion(buffer_get_address(__args_buffer__), buffer_tell(__args_buffer__));

    return __return_value__;
}

// Skipping function __app_attest_native_sha256 (no wrapper is required)


// Skipping function __app_attest_native_shutdown (no wrapper is required)


/// @ignore
function __GMAppAttest_get_decoders()
{
    static __decoders__ = [];
    return __decoders__;
}
/// @ignore
function __GMAppAttest_get_dispatcher()
{
    static __dispatcher__ = new __GMNativeFunctionDispatcher(__GMAppAttest_invocation_handler, __GMAppAttest_get_decoders());
    return __dispatcher__;
}
/// @ignore
function __GMAppAttest_is_available()
{
    static __available__ = extension_exists("GMAppAttest");
    return __available__;
}
// #####################################################################
// # Exports
// #####################################################################

#export __app_attest_native_generate_key, __app_attest_native_attest_key, __app_attest_native_generate_assertion
