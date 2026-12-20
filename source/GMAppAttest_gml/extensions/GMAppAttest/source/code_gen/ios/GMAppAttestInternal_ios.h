// ##### extgen :: Auto-generated file do not edit!! #####

#pragma once
#import <Foundation/Foundation.h>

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

@protocol GMAppAttestInterface <NSObject>
- (std::string)__app_attest_native_info;
- (std::string)__app_attest_native_generate_key:(gm::wire::GMFunction)callback;
- (std::string)__app_attest_native_attest_key:(std::string_view)key_id client_data_hash:(std::string_view)client_data_hash callback:(gm::wire::GMFunction)callback;
- (std::string)__app_attest_native_generate_assertion:(std::string_view)key_id client_data_hash:(std::string_view)client_data_hash callback:(gm::wire::GMFunction)callback;
- (std::string)__app_attest_native_sha256:(std::string_view)text;
- (void)__app_attest_native_shutdown;
@end


@interface GMAppAttestInternal : NSObject
- (char*)__EXT_NATIVE____app_attest_native_info;
- (char*)__EXT_NATIVE____app_attest_native_generate_key:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (char*)__EXT_NATIVE____app_attest_native_attest_key:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (char*)__EXT_NATIVE____app_attest_native_generate_assertion:(char*)__arg_buffer arg1:(double)__arg_buffer_length;
- (char*)__EXT_NATIVE____app_attest_native_sha256:(char*)text;
- (double)__EXT_NATIVE____app_attest_native_shutdown;
- (double)__EXT_NATIVE__GMAppAttest_invocation_handler:(char*)__ret_buffer arg1:(double)__ret_buffer_length;
@end


