//TEST:SIMPLE(filecheck=CHECK):-target spirv-asm -O0 -g2 -emit-spirv-directly
//TEST:SIMPLE(filecheck=NEG):-target spirv-asm -O0 -g2 -emit-spirv-directly

// Every kind of texture or sampler handle held in a named local, a `let`, or a
// parameter gets a DebugLocalVariable and a DebugValue on the handle value.
//
// Aggregates of handles keep getting no debug variable. Resource type
// legalization splits a struct of handles into separate values, so no single
// value describes it; this also holds for a generic local specialized to such a
// struct. Describing an array of handles would need a load of the whole
// descriptor array, which is invalid SPIR-V for a runtime-sized one.

[[vk::binding(0)]]
Texture2D<float4> inputTexture;

[[vk::binding(1)]]
SamplerState inputSampler;

[[vk::binding(2)]]
RWStructuredBuffer<float4> results;

[[vk::binding(3)]]
RWTexture2D<float4> outputImage;

[[vk::binding(4)]]
SamplerComparisonState shadowSampler;

[[vk::binding(5)]]
Texture2D<float4> textureArray[2];

[[vk::binding(6)]]
Sampler2D<float4> combinedSampler;

[[vk::binding(7)]]
Texture2D<float4> bindlessTextures[];

interface ISampleSource
{
    float4 fetch(float2 uv);
}

struct TextureAndSampler : ISampleSource
{
    Texture2D<float4> texture;
    SamplerState sampler;

    float4 fetch(float2 uv) { return texture.SampleLevel(sampler, uv, 0.0); }
}

float4 sampleThroughParams(Texture2D<float4> paramTexture, SamplerState paramSampler, float2 uv)
{
    return paramTexture.SampleLevel(paramSampler, uv, 0.0);
}

float4 sampleThroughGeneric<T : ISampleSource>(T source, float2 uv)
{
    T genericLocal = source;
    return genericLocal.fetch(uv);
}

[shader("compute")]
[numthreads(1, 1, 1)]
void computeMain(uint3 threadId : SV_DispatchThreadID)
{
    float2 uv = (float2(threadId.xy) + 0.5) / 64.0;

    RWTexture2D<float4> imageAlias = outputImage;
    SamplerComparisonState shadowAlias = shadowSampler;
    Sampler2D<float4> combinedAlias = combinedSampler;
    let letAlias = inputTexture;

    Texture2D<float4> arrayAlias[2] = textureArray;
    let bindlessAlias = bindlessTextures;

    TextureAndSampler pair;
    pair.texture = inputTexture;
    pair.sampler = inputSampler;

    float4 value = pair.fetch(uv);
    value += combinedAlias.SampleLevel(uv, 0.0);
    value += letAlias.SampleCmpLevelZero(shadowAlias, uv, 0.5);
    value += arrayAlias[threadId.x & 1].SampleLevel(inputSampler, uv, 0.0);
    value += bindlessAlias[NonUniformResourceIndex(threadId.x)].SampleLevel(inputSampler, uv, 0.0);
    value += sampleThroughParams(inputTexture, inputSampler, uv);
    value += sampleThroughGeneric(pair, uv);
    imageAlias[threadId.xy] = value;
    results[threadId.x] = value;
}

// CHECK-DAG: [[IMAGE_STR:%[0-9]+]] = OpString "imageAlias"
// CHECK-DAG: [[SHADOW_STR:%[0-9]+]] = OpString "shadowAlias"
// CHECK-DAG: [[COMBINED_STR:%[0-9]+]] = OpString "combinedAlias"
// CHECK-DAG: [[LET_STR:%[0-9]+]] = OpString "letAlias"
// CHECK-DAG: [[PARAM_TEX_STR:%[0-9]+]] = OpString "paramTexture"
// CHECK-DAG: [[PARAM_SAMP_STR:%[0-9]+]] = OpString "paramSampler"

// CHECK-DAG: [[IMAGE_VAR:%[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable [[IMAGE_STR]]
// CHECK-DAG: [[SHADOW_VAR:%[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable [[SHADOW_STR]]
// CHECK-DAG: [[COMBINED_VAR:%[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable [[COMBINED_STR]]
// CHECK-DAG: [[LET_VAR:%[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable [[LET_STR]]
// CHECK-DAG: [[PARAM_TEX_VAR:%[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable [[PARAM_TEX_STR]]
// CHECK-DAG: [[PARAM_SAMP_VAR:%[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable [[PARAM_SAMP_STR]]

// CHECK-LABEL: ; Function computeMain
// CHECK: [[IMAGE_VAL:%[0-9]+]] = OpLoad %{{[A-Za-z_0-9]+}} %outputImage
// CHECK-NEXT: DebugValue [[IMAGE_VAR]] [[IMAGE_VAL]]
// CHECK: [[SHADOW_VAL:%[0-9]+]] = OpLoad %{{[A-Za-z_0-9]+}} %shadowSampler
// CHECK-NEXT: DebugValue [[SHADOW_VAR]] [[SHADOW_VAL]]
// CHECK: [[COMBINED_VAL:%[0-9]+]] = OpLoad %{{[A-Za-z_0-9]+}} %combinedSampler
// CHECK-NEXT: DebugValue [[COMBINED_VAR]] [[COMBINED_VAL]]
// CHECK: [[LET_VAL:%[0-9]+]] = OpLoad %{{[A-Za-z_0-9]+}} %inputTexture
// CHECK-NEXT: DebugValue [[LET_VAR]] [[LET_VAL]]

// CHECK-LABEL: ; Function sampleThroughParams
// CHECK-DAG: DebugValue [[PARAM_TEX_VAR]] %{{[0-9]+}}
// CHECK-DAG: DebugValue [[PARAM_SAMP_VAR]] %{{[0-9]+}}

// NEG-NOT: OpString "pair"
// NEG-NOT: OpString "source"
// NEG-NOT: OpString "genericLocal"
// NEG-NOT: OpString "arrayAlias"
// NEG-NOT: OpString "bindlessAlias"
// NEG-NOT: _dbgvar_{{(imageAlias|shadowAlias|combinedAlias|letAlias|paramTexture|paramSampler)}}
// NEG-NOT: DebugDeclare %{{(imageAlias|shadowAlias|combinedAlias|letAlias|paramTexture|paramSampler)}}
