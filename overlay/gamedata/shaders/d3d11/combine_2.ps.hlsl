#include "common.hlsli"
#include "mblur.hlsli"
#include "dof.hlsli"

Texture3D s_lut;

float4 autoexposure_params; // x - ps_r2_autoexposure_key, y - ps_r2_autoexposure_min, z - ps_r2_autoexposure_max, w - ps_r2_autoexposure_bias
float4 bloom_params;        // x - ps_r2_bloom_amount, y - ps_r2_bloom_desaturation, z - ps_r2_bloom_tint_amount
float4 tonemap_params;      // x - ps_r2_tonemap_compression, y - ps_r2_tonemap_desaturation, z - ps_r2_tonemap_crossfeed
float4 bloom_tint;          // x - ps_r2_bloom_tint_color.r, y - ps_r2_bloom_tint_color.g, z - ps_r2_bloom_tint_color.b

float4 beam_fog_color;
float4 beam_fog_near;
float4 beam_fog_far;

float BeamFogProfile(float2 ViewSlope, float4 Section)
{
    float2 Offset = ViewSlope - Section.xy;
    float Profile = saturate(1.0f - dot(Offset, Offset) * Section.z);
    return Profile * Profile * Profile;
}

float3 FlashlightFog(float2 UV, float3 SceneColor)
{
    float2 ViewSlope = (UV * 2.0f - 1.0f) * float2(m_invP._11, -m_invP._22);
    float2 Profile = float2(BeamFogProfile(ViewSlope, beam_fog_near), BeamFogProfile(ViewSlope, beam_fog_far));
    float3 Fog = 0.0f;
    [branch]
    if (Profile.x + Profile.y > 0.0f)
    {
        // The upscaled texture stores 1 - device depth. Exclude first-person HUD pixels.
        float Depth = 1.0f - s_position.SampleLevel(smp_nofilter, UV, 0).x;
        float ViewDepth = -m_P._34 / max(m_P._33 - Depth, 1e-6f);
        float2 Visible = smoothstep(0.0f, 1.5f, ViewDepth * float2(beam_fog_near.w, beam_fog_far.w));
        float Scatter = dot(Profile * Visible, float2(0.55f, 0.45f));

        // Bound the peak before applying the profile so the center stays graded.
        float Peak = max(beam_fog_color.r, max(beam_fog_color.g, beam_fog_color.b));
        float3 Tint = beam_fog_color.rgb * (0.085f / (0.07f + Peak));
        Fog = Depth < 0.02f ? 0.0f : Tint * Scatter * (1.0f - saturate(SceneColor));
    }
    return Fog;
}

// Lost Alpha DC cinematic Technicolor / filmic grading pass (ported from LA DC combine_2_naa.ps)
float3 LostAlphaTechnicolorPass(float3 colorInput)
{
    static const float TechniAmount        = 0.25f;
    static const float TechniPower         = 4.0f;
    static const float redNegativeAmount   = 0.88f;
    static const float greenNegativeAmount = 0.88f;
    static const float blueNegativeAmount  = 0.88f;
    static const float3 cyanfilter         = float3(0.0f, 1.35f, 0.65f);
    static const float3 magentafilter      = float3(1.0f, 0.0f, 1.05f);
    static const float3 yellowfilter       = float3(1.7f, 1.6f, 0.05f);
    static const float2 redorangefilter    = float2(1.05f, 0.620f);
    static const float2 greenfilter        = float2(0.30f, 1.0f);
    static const float2 magentafilter2     = float2(1.0f, 1.05f);

    float3 tcol = saturate(colorInput);
    float2 rednegative_mul   = tcol.rg * (1.0f / (redNegativeAmount * TechniPower));
    float2 greennegative_mul = tcol.rg * (1.0f / (greenNegativeAmount * TechniPower));
    float2 bluenegative_mul  = tcol.rb * (1.0f / (blueNegativeAmount * TechniPower));

    float rednegative   = dot(redorangefilter, rednegative_mul);
    float greennegative = dot(greenfilter, greennegative_mul);
    float bluenegative  = dot(magentafilter2, bluenegative_mul);

    float3 redoutput   = rednegative.xxx + cyanfilter;
    float3 greenoutput = greennegative.xxx + magentafilter;
    float3 blueoutput  = bluenegative.xxx + yellowfilter;

    float3 result = redoutput * greenoutput * blueoutput;
    return lerp(tcol, result, TechniAmount);
}

float3 main(PSInputFullscreen I) : SV_Target
{
    float3 Color = max(0.0f, dof(I.texcoord));
#ifndef NO_BLOOM
    float4 Bloom = s_bloom.Sample(smp_rtlinear, I.texcoord);

#ifndef USE_NEW_BLOOM
    #ifdef USE_CGIM_BLOOM_TWEAK
        Bloom = BrokeBloom(Bloom);
    #endif

    #ifdef USE_LEGACY_LIGHT
        Color.xyz *= Color.xyz;
    #endif

    Color.xyz = Color.xyz + Bloom.xyz * 0.1666f * bloom_params.x;
    Color.xyz *= rcp(bloom_params.x + 1.0f);

    #ifdef USE_LEGACY_LIGHT
        Color.xyz = sqrt(Color.xyz);
    #endif
#else
    float Bloom_Luma = Luminance(Bloom.rgb);
    float3 Bloom_Desat = lerp(Bloom.rgb, Bloom_Luma.xxx, bloom_params.y);

    float Tint_Luma = max(Luminance(bloom_tint.rgb), 1e-4);
    float3 Tinted_Bloom = Bloom_Desat * bloom_tint.rgb / Tint_Luma;

    Bloom.rgb = lerp(Bloom_Desat, Tinted_Bloom, bloom_params.z);
    Color.rgb += bloom_params.x * Bloom.rgb;
#endif
#endif // NO_BLOOM

    float Exposure = s_tonemap.Load(uint3(0, 0, 0)).x;

#ifdef USE_NEW_ADAPT
    float adaptation_mult = 1.0f;
    Exposure = log2(autoexposure_params.x) - Exposure * adaptation_mult;
    Exposure += autoexposure_params.w;
    Exposure = clamp(Exposure, autoexposure_params.y, autoexposure_params.z);
    Exposure = exp2(Exposure);

    Color *= Exposure;
    Color.rgb = CommerceToneMapping(Color.rgb, tonemap_params.x, tonemap_params.y);
    Color.rgb = LinearToGamma(Color.rgb);
#else
    Color = tonemap(Color, Exposure);
#endif

    // Apply after exposure so dark adaptation cannot amplify the haze.
    [branch]
    if (beam_fog_color.w > 0.0f)
    {
        Color += FlashlightFog(I.texcoord, Color);
    }

#ifdef USE_LA_FILMIC_TONEMAP
    Color.rgb = Vibrance(Color.rgb, 0.12f);
    Color.rgb = LostAlphaTechnicolorPass(Color.rgb);
#endif

#ifdef USE_CROSSFEED
    Color.rgb = Crossfeed(Color.rgb, tonemap_params.z);
#endif

#ifdef USE_VIBRANCE
    Color.rgb = Vibrance(Color.rgb, tonemap_params.w);
#endif

#ifdef USE_CGIM_COLOR_TWEAK
    Color = CGIMTonemap(Color);
#endif

#ifdef USE_LUT_TEXTURE
    Color = s_lut.Sample(smp_rtlinear, saturate(Color)).xyz;
#endif

    return Color;
}
