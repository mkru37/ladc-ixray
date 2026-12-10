/*
    Screen-Space Global Illumination (SSGI) - raymarching pass (half-res)

    Lost Alpha IX / FEAT-001
    Style modelled on gtao_render.ps.hlsl (IX-Ray): view-space reconstruction via
    GbufferGetPointRealUnjitter(), view-space normals via NormalDecode().

    Inputs (bound by name):
        s_position  - hardware depth (1.0 == sky)
        s_normal    - encoded view-space normal (xy), see NormalDecode()
        s_image     - lit scene colour (direct light + GTAO, before tonemap) = bounced radiance
    Constants:
        ssgi_params.x - r4_ssgi_intensity   (not used here, applied in combine_2)
        ssgi_params.y - r4_ssgi_radius      (view-space metres)
        ssgi_params.z - r4_ssgi_samples     (total taps per pixel, clamped to 8..16)
        ssgi_params.w - unused

    Output:
        rgb - indirect irradiance / PI (multiply by receiver albedo to get outgoing radiance)
        a   - 1
*/

#include "common.hlsli"

float4 ssgi_params;

#define SSGI_RAYS         4        // cosine-weighted hemisphere directions per pixel
#define SSGI_MAX_DEPTH    60.0     // do not compute GI past this view distance
#define SSGI_SKY_WEIGHT   0.6      // contribution of visible sky as an emitter
#define SSGI_MAX_RADIANCE 1.5      // firefly clamp (pre-tonemap units)

// Soft Reinhard compression to tame single-ray fireflies from tiny emissive bulbs
float3 CompressRadiance(float3 rad)
{
    float peak = max(rad.r, max(rad.g, rad.b));
    rad *= rcp(1.0f + peak * 0.5f);
    return min(rad, SSGI_MAX_RADIANCE);
}

// Interleaved Gradient Noise (Jimenez 2014)
float IGN(float2 pixel, float frame)
{
    pixel += 5.588238f * frame;
    return frac(52.9829189f * frac(dot(pixel, float2(0.06711056f, 0.00583715f))));
}

float3 ProjectToUV(float3 view_pos)
{
    float4 c = mul(m_P, float4(view_pos, 1.0f));
    float inv_w = rcp(c.w);
    return float3(c.xy * float2(0.5f, -0.5f) * inv_w + 0.5f, c.w);
}

float4 main(PSInputFullscreen I) : SV_Target
{
    float2 uv = I.texcoord.xy;

    // Sky never receives GI
    float zbuffer = s_position.SampleLevel(smp_nofilter, uv, 0.0f).x;
    if (zbuffer >= 1.0f)
        return float4(0.0f, 0.0f, 0.0f, 1.0f);

    float3 P = GbufferGetPointRealUnjitter(uv, zbuffer);
    if (P.z > SSGI_MAX_DEPTH)
        return float4(0.0f, 0.0f, 0.0f, 1.0f);

    float3 N = s_normal.SampleLevel(smp_nofilter, uv, 0.0f).xyz;
    N = NormalDecode(N.xy * 2.0f - 1.0f);

    // Settings
    float radius = max(ssgi_params.y, 0.1f);
    int   taps   = clamp((int)(ssgi_params.z + 0.5f), 8, 16);
    int   steps  = max(taps / SSGI_RAYS, 3);

    // Shift origin along the normal to kill self-intersection on bumpy surfaces
    float3 origin = P + N * 0.03f;

    // Tangent frame
    float3 up = abs(N.y) < 0.99f ? float3(0.0f, 1.0f, 0.0f) : float3(1.0f, 0.0f, 0.0f);
    float3 T = normalize(cross(up, N));
    float3 B = cross(N, T);

    // IGN noise (temporally animated)
    float frame = fmod(m_taa_jitter.w, 64.0f);
    float ign_a = IGN(I.hpos.xy, frame);
    float ign_b = IGN(I.hpos.yx + 17.0f, frame);

    float3 gi = 0.0f;

    [loop]
    for (int r = 0; r < SSGI_RAYS; r++)
    {
        // R2 low-discrepancy offset per ray, base randomness from IGN
        float2 xi = frac(float2(ign_a, ign_b) + (float)r * float2(0.7548776662f, 0.5698402910f));

        // Cosine-weighted hemisphere sampling (pdf = cos_t / PI -> cancels NdotL / PI)
        float cos_t = sqrt(saturate(xi.x));
        float sin_t = sqrt(saturate(1.0f - xi.x));
        float phi   = 6.2831853f * xi.y;
        float3 L = T * (sin_t * cos(phi)) + B * (sin_t * sin(phi)) + N * cos_t;

        float step_jitter = frac(ign_a * 7.0f + (float)r * 0.25f);

        [loop]
        for (int s = 0; s < steps; s++)
        {
            float t = ((float)s + step_jitter) / (float)steps;
            float dist = max(radius * t * t, 0.05f);

            float3 sample_pos = origin + L * dist;
            float3 proj = ProjectToUV(sample_pos);

            // Ray left the screen / went behind the camera
            if (proj.z <= 0.0f || any(proj.xy != saturate(proj.xy)))
                break;

            float s_depth = s_position.SampleLevel(smp_nofilter, proj.xy, 0.0f).x;

            // Visible sky along the ray -> sky acts as light source, ray is unoccluded up to here
            if (s_depth >= 1.0f)
            {
                float3 sky = s_image.SampleLevel(smp_rtlinear, proj.xy, 0.0f).rgb;
#ifdef USE_LEGACY_LIGHT
                sky *= sky;
#endif
                sky = CompressRadiance(sky);
                gi += sky * SSGI_SKY_WEIGHT * saturate(1.0f - t * t);
                break;
            }

            float3 scene_pos = GbufferGetPointRealUnjitter(proj.xy, s_depth);

            // Thickness test: ray point is behind the visible surface, but not hopelessly behind
            float dz = sample_pos.z - scene_pos.z;
            float thickness = 0.3f + dist * 0.5f;

            if (dz > 0.03f && dz < thickness)
            {
                float3 hit_N = s_normal.SampleLevel(smp_nofilter, proj.xy, 0.0f).xyz;
                hit_N = NormalDecode(hit_N.xy * 2.0f - 1.0f);

                // Hit surface must face the receiver
                float facing = saturate(-dot(hit_N, L));

                // Distance attenuation by r4_ssgi_radius
                float3 d = scene_pos - P;
                float att = saturate(1.0f - dot(d, d) / (radius * radius));

                float3 radiance = s_image.SampleLevel(smp_rtlinear, proj.xy, 0.0f).rgb;
#ifdef USE_LEGACY_LIGHT
                radiance *= radiance;
#endif
                radiance = CompressRadiance(radiance);

                gi += radiance * att * lerp(0.35f, 1.0f, facing);
                break;
            }
        }
    }

    // Cosine-weighted Monte-Carlo estimator: E/PI = mean(Li)
    gi /= (float)SSGI_RAYS;

    return float4(gi, 1.0f);
}
