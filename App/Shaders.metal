#include <metal_stdlib>
using namespace metal;

struct VertexOut {
    float4 position [[position]];
    float2 uv;
};

struct WorldUniforms {
    float2 size;
    float isInWorld;
    float nightFactor;
};

struct BloomUniforms {
    float2 dir;
};

struct CompositeUniforms {
    float2 logicSize;
    float lensX;
    float lensY;
    float lensR;
    float2 stretch;
    float dreamMix;
};

constexpr sampler sWrapNearest(coord::normalized, address::repeat, filter::nearest);
constexpr sampler sWrapLinear(coord::normalized, address::repeat, filter::linear);

vertex VertexOut quadVertex(uint vid [[vertex_id]]) {
    const float2 pos[6] = {
        float2(-1, -1), float2( 1, -1), float2(-1,  1),
        float2(-1,  1), float2( 1, -1), float2( 1,  1)
    };
    VertexOut out;
    out.position = float4(pos[vid], 0.0, 1.0);
    out.uv = float2(pos[vid].x * 0.5 + 0.5, 0.5 - pos[vid].y * 0.5);
    return out;
}

fragment float4 worldFragment(
    VertexOut in [[stage_in]],
    texture2d<float> albedoTex [[texture(0)]],
    texture2d<float> emitTex   [[texture(1)]],
    constant WorldUniforms& u  [[buffer(0)]]
) {
    constexpr float bayer[16] = {
         0.0/16.0,  8.0/16.0,  2.0/16.0, 10.0/16.0,
        12.0/16.0,  4.0/16.0, 14.0/16.0,  6.0/16.0,
         3.0/16.0, 11.0/16.0,  1.0/16.0,  9.0/16.0,
        15.0/16.0,  7.0/16.0, 13.0/16.0,  5.0/16.0
    };

    float2 texel = 1.0 / u.size;
    float2 uv = float2(fract(in.uv.x), clamp(in.uv.y, 0.0005, 0.9995));
    float4 base = albedoTex.sample(sWrapNearest, uv);
    float3 emit = emitTex.sample(sWrapNearest, uv).rgb;

    float fg = step(0.5, base.a);
    float nL = step(0.5, albedoTex.sample(sWrapNearest, uv + float2(-texel.x, 0.0)).a);
    float nR = step(0.5, albedoTex.sample(sWrapNearest, uv + float2( texel.x, 0.0)).a);
    float nU = step(0.5, albedoTex.sample(sWrapNearest, uv + float2(0.0, -texel.y)).a);
    float nD = step(0.5, albedoTex.sample(sWrapNearest, uv + float2(0.0,  texel.y)).a);
    float outline = (1.0 - fg) * max(max(nL, nR), max(nU, nD));

    float3 col = base.rgb;
    float h = 1.0 - clamp(uv.y, 0.0, 1.0);
    float3 warmTop = mix(float3(1.05, 1.02, 0.97), float3(1.12, 1.04, 0.92), u.isInWorld);
    float3 coolBot = mix(float3(0.85, 0.88, 0.97), float3(0.78, 0.85, 1.08), u.isInWorld);
    col *= mix(float3(1.0), mix(coolBot, warmTop, smoothstep(0.08, 0.92, h)), 0.8);

    if (outline > 0.5) {
        float3 ot = mix(float3(0.07, 0.08, 0.10), float3(0.06, 0.04, 0.14), u.isInWorld);
        col = mix(col, ot, 0.78);
    }

    int2 px = int2(fmod(floor(in.position.xy), 4.0));
    float bay = bayer[px.y * 4 + px.x] - 0.5;

    if (u.isInWorld < 0.5) {
        float lum = dot(col, float3(0.299, 0.587, 0.114));
        lum = clamp(lum + bay * 0.068, 0.0, 1.0);
        lum = floor(lum * 22.0 + 0.5) / 22.0;
        col = mix(col, float3(lum * 0.94, lum * 0.96, lum * 1.02), 0.93) + emit * 0.2;
    } else {
        float lum = dot(col, float3(0.299, 0.587, 0.114));
        col = mix(float3(lum), col, 1.32);
        col = clamp(col + bay * 0.028, 0.0, 1.0) + emit * 1.1;
    }

    col *= mix(1.0, 0.92, u.nightFactor * (1.0 - u.isInWorld));
    return float4(clamp(col, 0.0, 1.0), 1.0);
}

fragment float4 bloomFragment(
    VertexOut in [[stage_in]],
    texture2d<float> tex    [[texture(0)]],
    constant BloomUniforms& u [[buffer(0)]]
) {
    float2 uv = in.uv;
    float3 sum = tex.sample(sWrapLinear, uv).rgb * 0.227027;
    sum += tex.sample(sWrapLinear, float2(fract(uv.x + u.dir.x * 1.6), clamp(uv.y + u.dir.y * 1.6, 0.0005, 0.9995))).rgb * 0.316216;
    sum += tex.sample(sWrapLinear, float2(fract(uv.x - u.dir.x * 1.6), clamp(uv.y - u.dir.y * 1.6, 0.0005, 0.9995))).rgb * 0.316216;
    sum += tex.sample(sWrapLinear, float2(fract(uv.x + u.dir.x * 3.8), clamp(uv.y + u.dir.y * 3.8, 0.0005, 0.9995))).rgb * 0.070270;
    sum += tex.sample(sWrapLinear, float2(fract(uv.x - u.dir.x * 3.8), clamp(uv.y - u.dir.y * 3.8, 0.0005, 0.9995))).rgb * 0.070270;
    return float4(sum, 1.0);
}

static float3 sampleWorldCrisp(texture2d<float> litTex, texture2d<float> bloomTex, float2 logicPos, float2 logicSize, float bloomAmt) {
    float2 uv = float2(fract(logicPos.x / logicSize.x), clamp(logicPos.y / logicSize.y, 0.0005, 0.9995));
    return litTex.sample(sWrapNearest, uv).rgb + bloomTex.sample(sWrapLinear, uv).rgb * bloomAmt;
}

fragment float4 compositeFragment(
    VertexOut in [[stage_in]],
    texture2d<float> outWorld [[texture(0)]],
    texture2d<float> inWorld  [[texture(1)]],
    texture2d<float> outBloom [[texture(2)]],
    texture2d<float> inBloom  [[texture(3)]],
    constant CompositeUniforms& u [[buffer(0)]]
) {
    float2 logicPos = in.uv * u.logicSize;
    float dx = logicPos.x - u.lensX;
    if (dx >  u.logicSize.x * 0.5) dx -= u.logicSize.x;
    if (dx < -u.logicSize.x * 0.5) dx += u.logicSize.x;
    float dy = logicPos.y - u.lensY;

    float2 jellyOffset = float2(dx / u.stretch.x, dy / u.stretch.y);
    float dist = length(jellyOffset);
    float r = dist / u.lensR;

    float3 outCol = sampleWorldCrisp(outWorld, outBloom, logicPos, u.logicSize, 0.32);
    if (r > 1.0 && r < 1.22) {
        outCol *= (1.0 - smoothstep(1.22, 1.0, r) * 0.44);
    }
    if (r > 1.0) {
        return float4(clamp(outCol, 0.0, 1.0), 1.0);
    }

    float2 dir = dist > 0.0001 ? jellyOffset / dist : float2(0.0);
    float mag = 1.16;
    float2 center = float2(u.lensX, u.lensY);

    float3 inCol;
    if (r <= 0.68) {
        inCol = sampleWorldCrisp(inWorld, inBloom, center + float2(dx, dy) / mag, u.logicSize, 0.68);
    } else {
        float edgeT = (r - 0.68) / 0.32;
        float edgeEase = edgeT * edgeT * (3.0 - 2.0 * edgeT);
        float refractF = mix(1.0 / mag, 0.46, edgeEase);
        float2 baseOff = dir * (dist * refractF) * u.stretch;
        float2 dispVec = dir * (edgeEase * 1.45) * u.stretch;
        float cr = sampleWorldCrisp(inWorld, inBloom, center + baseOff + dispVec * 1.05, u.logicSize, 0.72).r;
        float cg = sampleWorldCrisp(inWorld, inBloom, center + baseOff, u.logicSize, 0.72).g;
        float cb = sampleWorldCrisp(inWorld, inBloom, center + baseOff - dispVec * 1.05, u.logicSize, 0.72).b;
        inCol = float3(cr, cg, cb);

        float3 glassTint = mix(float3(0.42, 0.58, 1.0), float3(0.70, 0.42, 1.0), 0.5 + 0.5 * dir.x);
        inCol = mix(inCol, inCol * 0.76 + glassTint * 0.40, edgeEase * 0.40);
    }

    if (u.dreamMix > 0.01) {
        inCol += float3(0.18, 0.14, 0.44) * ((1.0 - r * 0.45) * u.dreamMix * 0.16);
    }

    float fresnel = pow(clamp(r, 0.0, 1.0), 3.6);
    float3 rimColor = mix(float3(0.60, 0.78, 1.0), float3(0.84, 0.68, 1.0), 0.5 + 0.5 * dir.x);
    inCol += rimColor * fresnel * 0.55;

    float specDist = length((jellyOffset / u.lensR) - float2(-0.46, -0.48));
    float specArc = smoothstep(0.38, 0.02, specDist) * smoothstep(0.35, 0.85, r);
    inCol += float3(0.94, 0.97, 1.0) * specArc * 0.46;

    float rimLine = smoothstep(0.945, 0.985, r) * smoothstep(1.0, 0.985, r);
    inCol += float3(0.86, 0.93, 1.0) * rimLine * 0.68;

    return float4(clamp(mix(outCol, inCol, smoothstep(1.0, 0.97, r)), 0.0, 1.0), 1.0);
}