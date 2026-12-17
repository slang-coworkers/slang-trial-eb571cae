//TEST:SIMPLE(filecheck=CHECK):-target spirv-asm -O0 -g2 -emit-spirv-directly
//TEST:SIMPLE(filecheck=NEG):-target spirv-asm -O0 -g2 -emit-spirv-directly

// Named function-local aliases of texture and sampler handles must keep their
// source-level debug variables. Opaque handles cannot live in a function-scope
// OpVariable, so each alias gets a DebugLocalVariable plus a DebugValue bound to
// the loaded handle, with no backing `_dbgvar_` OpVariable or DebugDeclare.

[[vk::binding(0)]]
Texture2D<float4> inputTexture;

[[vk::binding(1)]]
SamplerState inputSampler;

[[vk::binding(2)]]
RWStructuredBuffer<float4> results;

[shader("compute")]
[numthreads(1, 1, 1)]
void debugResourceAliases(uint3 threadId : SV_DispatchThreadID)
{
    int scalarMarker = 5;
    Texture2D<float4> textureAlias = inputTexture;
    SamplerState samplerAlias = inputSampler;

    float2 uv = (float2(threadId.xy) + 0.5) / 64.0;
    float4 sampledValue = textureAlias.SampleLevel(samplerAlias, uv, 0.0);
    results[threadId.x] =
        sampledValue + float4(float(scalarMarker) * 0.001, 0.0, 0.0, 0.0);
}

// CHECK-DAG: [[TEX_STR:%[0-9]+]] = OpString "textureAlias"
// CHECK-DAG: [[SAMP_STR:%[0-9]+]] = OpString "samplerAlias"
// CHECK-DAG: [[SCALAR_STR:%[0-9]+]] = OpString "scalarMarker"

// CHECK-DAG: [[TEX_VAR:%[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable [[TEX_STR]]
// CHECK-DAG: [[SAMP_VAR:%[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable [[SAMP_STR]]
// CHECK-DAG: [[SCALAR_VAR:%[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable [[SCALAR_STR]]

// The scalar control keeps its backing variable and DebugDeclare.
// CHECK-LABEL: ; Function debugResourceAliases
// CHECK-DAG: DebugDeclare [[SCALAR_VAR]] %_dbgvar_scalarMarker

// CHECK: [[TEX_VAL:%[A-Za-z_0-9]+]] = OpLoad %{{[A-Za-z_0-9]+}} %inputTexture
// CHECK-NEXT: DebugValue [[TEX_VAR]] [[TEX_VAL]]
// CHECK: [[SAMP_VAL:%[A-Za-z_0-9]+]] = OpLoad %{{[A-Za-z_0-9]+}} %inputSampler
// CHECK-NEXT: DebugValue [[SAMP_VAR]] [[SAMP_VAL]]
// CHECK: OpSampledImage

// NEG-NOT: _dbgvar_textureAlias
// NEG-NOT: _dbgvar_samplerAlias
// NEG-NOT: DebugDeclare %textureAlias
// NEG-NOT: DebugDeclare %samplerAlias
