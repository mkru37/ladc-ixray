/*
    SSGI edge-aware bilateral denoise (5x5, half-res)

    Lost Alpha IX / FEAT-001

    Weights = spatial gaussian * view-depth similarity (s_position) * normal similarity (s_normal),
    so indirect light cannot bleed across wall edges or depth discontinuities.

    Inputs:
        t_ssgi      - raw SSGI (half-res)
        s_position  - hardware depth
        s_normal    - encoded view-space normal
*/

#include "common.hlsli"

Texture2D t_ssgi;

#define DENOISE_RADIUS 2

float4 main(PSInputFullscreen I) : SV_Target
{
    float2 uv = I.texcoord.xy;

    float zc_raw = s_position.SampleLevel(smp_nofilter, uv, 0.0f).x;
    if (zc_raw >= 1.0f)
        return float4(0.0f, 0.0f, 0.0f, 1.0f);

    float3 Pc = GbufferGetPointRealUnjitter(uv, zc_raw);
    float3 Nc = s_normal.SampleLevel(smp_nofilter, uv, 0.0f).xyz;
    Nc = NormalDecode(Nc.xy * 2.0f - 1.0f);

    // Texel size of the (half-res) SSGI target
    uint w, h;
    t_ssgi.GetDimensions(w, h);
    float2 texel = rcp(float2(w, h));

    float depth_sigma = 0.05f * Pc.z + 0.025f;
    float2 stride = texel * 1.5f;

    float3 sum = 0.0f;
    float  wsum = 0.0f;

    [unroll]
    for (int y = -DENOISE_RADIUS; y <= DENOISE_RADIUS; y++)
    {
        [unroll]
        for (int x = -DENOISE_RADIUS; x <= DENOISE_RADIUS; x++)
        {
            float2 suv = uv + float2(x, y) * stride;

            float  sz_raw = s_position.SampleLevel(smp_nofilter, suv, 0.0f).x;
            if (sz_raw >= 1.0f)
                continue; // never pull light from sky pixels

            float3 Ps = GbufferGetPointRealUnjitter(suv, sz_raw);
            float3 Ns = s_normal.SampleLevel(smp_nofilter, suv, 0.0f).xyz;
            Ns = NormalDecode(Ns.xy * 2.0f - 1.0f);

            float dz = (Ps.z - Pc.z) / depth_sigma;
            float w_depth  = exp(-0.5f * dz * dz);
            // Soft normal weight: preserves 90-deg corners while smoothing across bump-mapped walls
            float w_normal = pow(saturate(dot(Nc, Ns)), 6.0f);
            float w_space  = exp(-0.5f * float(x * x + y * y) / 3.0f);

            float wt = w_depth * w_normal * w_space;

            sum  += t_ssgi.SampleLevel(smp_rtlinear, suv, 0.0f).rgb * wt;
            wsum += wt;
        }
    }

    return float4(sum / max(wsum, 1e-4f), 1.0f);
}
