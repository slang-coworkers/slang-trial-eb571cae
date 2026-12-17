#ifndef SLANG_IR_INSERT_DEBUG_VALUE_STORE_H
#define SLANG_IR_INSERT_DEBUG_VALUE_STORE_H

#include "core/slang-basic.h"

namespace Slang
{
struct IRModule;
struct IRType;
struct IRFunc;
struct IRInst;

struct DebugValueStoreContext
{
    Dictionary<IRType*, bool> m_mapTypeToDebugability;

    // True if a variable of `type` gets a debug variable: either a texture or sampler handle,
    // or a data type that `isDebuggableDataType` accepts.
    bool isDebuggableType(IRType* type);

    // True if `type` is a texture (including a combined texture-sampler or a GLSL image) or a
    // sampler state. A debug variable of such a type has no backing storage and is described
    // only by `DebugValue` on the handle value.
    static bool isDebuggableHandleType(IRType* type);

    // True if `type` is data a debugger can show: basic, vector, matrix, pointer and enum
    // types, generic type parameters, and structs and arrays built from them.
    bool isDebuggableDataType(IRType* type);

    void insertDebugValueStore(IRFunc* func);
    bool isTypeKind(IRInst* inst);
};
void insertDebugValueStore(DebugValueStoreContext& context, IRModule* module);

} // namespace Slang

#endif // SLANG_IR_INSERT_DEBUG_VALUE_STORE_H
