import Foundation

/// Runtime-compiled Metal 2.0 shaders (no offline `metal` toolchain required).
enum MetalShaders {
    static let source: String = #"""
    #include <metal_stdlib>
    using namespace metal;

    struct SpriteInstance {
        float4 destRect; // (x, y, w, h) in points, bottom-left origin
        float4 uvRect;   // (u0, v0, uw, vh) normalized [0, 1]
        float4 tint;     // straight (r, g, b, a)
        float4 flags;    // (filterMode, solidMode, cornerRadiusPt, unused)
    };

    struct ViewportUniforms {
        float2 viewportSize;
        float backingScale;
        float time;
    };

    struct RoomLightingUniforms {
        float4 gridMetrics;    // (gridW, gridH, cx, topY)
        float4 roomParams;     // (halfW, isoSlope, elapsed, isDark)
        float4 skyTop;
        float4 skyMid;
        float4 skyBottom;
        float4 sunParams;      // (sunAlpha, sunV, sunZ, 0)
        float4 sunColor;
        float4 nightSkyParams; // (moonAlpha, moonV, moonZ, starAlpha)
        float4 rayParams;      // (cloudAlpha, cloudShiftV, rayReachU, raySkewV)
        float4 floorPatch;     // (r, g, b, strength)
        float4 shaft;          // (r, g, b, strength)
        float4 envFlags;       // (lampGlowStrength, doorGlowStrength, showDustMotes, weatherKind)
        float4 weatherParams;  // (weatherIntensity, windowHovered, propTintR, propTintG)
        float4 propParams;     // (propTintB, 0, 0, prelit room)
    };

    struct SpriteVaryings {
        float4 position [[position]];
        float2 uv;
        float2 localPt;
        float2 quadSize;
        float4 tint;
        float4 flags;
    };

    vertex SpriteVaryings spriteVertex(
        uint vid [[vertex_id]],
        uint iid [[instance_id]],
        constant SpriteInstance* instances [[buffer(0)]],
        constant ViewportUniforms& viewport [[buffer(1)]]
    ) {
        SpriteInstance inst = instances[iid];
        float2 corner = float2(float(vid & 1u), float((vid >> 1u) & 1u));
        float2 posPt = inst.destRect.xy + corner * inst.destRect.zw;
        float2 ndc = (posPt / max(viewport.viewportSize, float2(1.0))) * 2.0 - 1.0;

        SpriteVaryings out;
        out.position = float4(ndc, 0.0, 1.0);
        // CGContext raster rows are top-down: screen top (corner.y=1) maps to v0, bottom (corner.y=0) to v0+vh.
        out.uv = float2(
            inst.uvRect.x + corner.x * inst.uvRect.z,
            inst.uvRect.y + (1.0 - corner.y) * inst.uvRect.w
        );
        out.localPt = corner * inst.destRect.zw;
        out.quadSize = inst.destRect.zw;
        out.tint = inst.tint;
        out.flags = inst.flags;
        return out;
    }

    fragment float4 spriteFragment(
        SpriteVaryings in [[stage_in]],
        texture2d<float> atlasTex [[texture(0)]]
    ) {
        constexpr sampler nearestSampler(coord::normalized, address::clamp_to_edge, filter::nearest);
        constexpr sampler linearSampler(coord::normalized, address::clamp_to_edge, filter::linear);

        float solidMode = in.flags.y;
        if (solidMode > 1.5) {
            // Analytical SDF rounded rectangle (used for smooth radial glow & rounded accents)
            float2 halfSize = in.quadSize * 0.5;
            float r = min(in.flags.z, min(halfSize.x, halfSize.y));
            float2 p = abs(in.localPt - halfSize) - (halfSize - r);
            float dist = length(max(p, 0.0)) + min(max(p.x, p.y), 0.0) - r;
            float cov = clamp(0.5 - dist, 0.0, 1.0);
            float a = in.tint.a * cov;
            return float4(in.tint.rgb * a, a);
        }
        if (solidMode > 0.5) {
            float a = in.tint.a;
            return float4(in.tint.rgb * a, a);
        }

        float4 tex = (in.flags.x > 0.5)
            ? atlasTex.sample(linearSampler, in.uv)
            : atlasTex.sample(nearestSampler, in.uv);
        // Atlas textures hold premultiplied RGB; in.tint is straight RGBA.
        return float4(tex.rgb * in.tint.rgb * in.tint.a, tex.a * in.tint.a);
    }

    // MARK: - 2.5D Isometric Room Lighting & Weather Pass

    struct RoomVaryings {
        float4 position [[position]];
        float2 uv;
    };

    vertex RoomVaryings roomFullscreenVertex(uint vid [[vertex_id]]) {
        float2 ndc = float2(
            (vid == 1) ? 3.0 : -1.0,
            (vid == 2) ? 3.0 : -1.0
        );
        RoomVaryings out;
        out.position = float4(ndc, 0.0, 1.0);
        // uv (0,0) = top-left of room grid, (1,1) = bottom-right
        out.uv = float2((ndc.x + 1.0) * 0.5, 1.0 - (ndc.y + 1.0) * 0.5);
        return out;
    }

    inline float3 applyWarmLight(float3 dst, float3 lightRGB, float strength) {
        float s = clamp(strength, 0.0, 1.0);
        if (s <= 0.002) { return dst; }
        float sr = min(1.0, dst.r + (1.0 - dst.r) * lightRGB.r * s + lightRGB.r * s * 0.22);
        float sg = min(1.0, dst.g + (1.0 - dst.g) * lightRGB.g * s + lightRGB.g * s * 0.16);
        float sb = (lightRGB.b < 0.6)
            ? min(1.0, dst.b * (1.0 - s * 0.25) + lightRGB.b * s * 0.65)
            : min(1.0, dst.b + (1.0 - dst.b) * lightRGB.b * s);
        return float3(sr, sg, sb);
    }

    inline float2 isoProject(float u, float v, float z, float cx, float topY, float halfW, float isoSlope) {
        return float2(cx + (u - v) * halfW, topY + (u + v) * (halfW * isoSlope) - z);
    }

    inline float sdSegment(float2 p, float2 a, float2 b) {
        float2 pa = p - a, ba = b - a;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
        return length(pa - ba * h);
    }

    fragment float4 roomLightingFragment(
        RoomVaryings in [[stage_in]],
        texture2d<float> baseTex [[texture(0)]],
        texture2d<float> maskTex [[texture(1)]],
        constant RoomLightingUniforms& u [[buffer(0)]]
    ) {
        constexpr sampler nearestSampler(coord::normalized, address::clamp_to_edge, filter::nearest);

        float3 color = baseTex.sample(nearestSampler, in.uv).rgb;
        if (u.propParams.w > 0.5) return float4(color, 1.0);
        float4 mask = maskTex.sample(nearestSampler, in.uv);

        float gridW = u.gridMetrics.x;
        float gridH = u.gridMetrics.y;
        float cx = u.gridMetrics.z;
        float topY = u.gridMetrics.w;
        float halfW = u.roomParams.x;
        float isoSlope = u.roomParams.y;
        float elapsed = u.roomParams.z;
        bool isDark = u.roomParams.w > 0.5;
        float isoYScale = halfW * isoSlope;

        float gx = in.uv.x * gridW;
        float gy = in.uv.y * gridH;
        float2 gp = float2(floor(gx) + 0.5, floor(gy) + 0.5);

        // 1. Dynamic Prop Lighting Tint (mask.b = prop, mask.a = lit lamp shade top)
        if (mask.b > 0.5) {
            float3 tint = (mask.a > 0.5 && u.envFlags.x > 0.1)
                ? float3(1.06, 0.96, 0.78)
                : float3(u.weatherParams.z, u.weatherParams.w, u.propParams.x);
            color = clamp(color * tint, 0.0, 1.0);
        }

        // 2. Window Glass Sky + Celestials + Weather (mask.r > 0.5)
        if (mask.r > 0.5) {
            float v0 = 0.44, v1 = 0.74;
            float z0 = 26.0, z1 = 72.0;
            float v = (cx - gp.x) / halfW;
            float floorY = topY + v * isoYScale;
            float z = floorY - gp.y;
            float zNorm = clamp((z - z0) / (z1 - z0), 0.0, 1.0);
            float vNorm = clamp((v - v0) / (v1 - v0), 0.0, 1.0);

            color = (zNorm > 0.5)
                ? mix(u.skyMid.rgb, u.skyTop.rgb, (zNorm - 0.5) * 2.0)
                : mix(u.skyBottom.rgb, u.skyMid.rgb, zNorm * 2.0);

            // Stars
            float starAlpha = u.nightSkyParams.w;
            if (starAlpha > 0.05) {
                const float2 stars[6] = {
                    float2(0.66, 62.0), float2(0.58, 63.0), float2(0.70, 52.0),
                    float2(0.64, 42.0), float2(0.50, 38.0), float2(0.68, 36.0)
                };
                for (int i = 0; i < 6; ++i) {
                    float2 sp = floor(isoProject(0.0, stars[i].x, stars[i].y, cx, topY, halfW, isoSlope) + 0.5) + 0.5;
                    float d = abs(gp.x - sp.x) + abs(gp.y - sp.y);
                    bool big = (i == 0 || i == 5);
                    if (d < 0.5) {
                        color = applyWarmLight(color, float3(0.95, 0.96, 1.0), starAlpha * 0.92);
                    } else if (big && d < 1.5) {
                        color = applyWarmLight(color, float3(0.8, 0.9, 1.0), starAlpha * 0.42);
                    }
                }
            }

            // Moon crescent
            float moonAlpha = u.nightSkyParams.x;
            if (moonAlpha > 0.08) {
                float2 mp = isoProject(0.0, u.nightSkyParams.y, u.nightSkyParams.z, cx, topY, halfW, isoSlope);
                float md = length(gp - mp);
                float cut = length(gp - (mp + float2(2.2, -0.6)));
                if (md < 3.4 && cut > 2.4) {
                    float3 moonCol = (md < 2.2) ? float3(0.996, 0.941, 0.541) : float3(1.0, 0.984, 0.922);
                    color = mix(color, moonCol, clamp(moonAlpha, 0.0, 1.0));
                }
            }

            // Sun disc & glow
            float sunAlpha = u.sunParams.x;
            if (sunAlpha > 0.08) {
                float2 sp = isoProject(0.0, u.sunParams.y, u.sunParams.z, cx, topY, halfW, isoSlope);
                float2 d = gp - sp;
                float d2 = dot(d, d);
                if (d2 <= 18.0 && sunAlpha > 0.25) {
                    color = u.sunColor.rgb;
                } else if (d2 <= 64.0) {
                    float falloff = (1.0 - d2 / 64.0) * sunAlpha * 0.45;
                    color = applyWarmLight(color, u.sunColor.rgb, falloff);
                }
            }

            // Daytime clouds
            float cloudAlpha = u.rayParams.x;
            if (cloudAlpha > 0.15) {
                float shift = u.rayParams.y;
                const float3 clouds[3] = {
                    float3(0.65 + shift, 58.0, 7.0),
                    float3(0.53 + shift * 0.7, 55.0, 5.0),
                    float3(0.66 - shift * 0.8, 37.0, 6.0)
                };
                for (int i = 0; i < 3; ++i) {
                    float2 cp = isoProject(0.0, clouds[i].x, clouds[i].y, cx, topY, halfW, isoSlope);
                    float dx = abs(gp.x - cp.x);
                    float dy = gp.y - cp.y;
                    if ((abs(dy) < 0.6 && dx <= clouds[i].z) || (abs(dy + 1.0) < 0.6 && dx < clouds[i].z - 2.0)) {
                        color = mix(color, float3(1.0, 0.992, 0.965), clamp(cloudAlpha, 0.0, 1.0));
                    }
                }
            }

            // Weather inside glass: Rain (1) & Snow (3)
            int wKind = int(u.envFlags.w + 0.5);
            float wIntensity = u.weatherParams.x;
            if (wKind == 1) {
                int streakCount = int(round(22.0 * wIntensity));
                float3 rainCol = isDark ? float3(0.612, 0.761, 0.941) : float3(0.812, 0.886, 0.969);
                for (int i = 0; i < 22; ++i) {
                    if (i >= streakCount) { break; }
                    float seed = float(i) * 1.6180339;
                    float speed = 1.15 + fmod(seed, 0.65);
                    float prog = fract(elapsed * speed + seed);
                    float rv = mix(0.46, 0.72, fract(seed * 7.3)) - prog * 0.04;
                    float rz = mix(69.0, 29.0, prog);
                    float2 rp = isoProject(0.0, rv, rz, cx, topY, halfW, isoSlope);
                    float d = sdSegment(gp, rp, rp + float2(1.5, -3.5));
                    if (d < 0.75) {
                        color = mix(color, rainCol, 0.75 * wIntensity);
                    }
                }
            } else if (wKind == 3) {
                // Snow pile on sill and mullion
                float pileH = max(2.0, round(3.5 * wIntensity));
                float bump = (fmod(floor(gp.x) * 7.0, 3.0) < 0.5) ? 1.0 : 0.0;
                if (z - z0 <= pileH + bump + 2.5 || (z > 47.5 && z < 50.5 + bump)) {
                    float3 snowCol = isDark ? float3(0.863, 0.910, 0.980) : float3(1.0, 1.0, 1.0);
                    color = snowCol;
                }
                int flakeCount = int(round(26.0 * wIntensity));
                for (int i = 0; i < 26; ++i) {
                    if (i >= flakeCount) { break; }
                    float seed = float(i) * 1.913;
                    float speed = 0.22 + fmod(seed, 0.18);
                    float prog = fract(elapsed * speed + seed);
                    float sway = sin(elapsed * 1.8 + seed * 5.0) * 0.015;
                    float fv = mix(0.46, 0.72, fract(seed * 5.7)) + sway;
                    float fz = mix(69.0, 29.0, prog);
                    float2 fp = isoProject(0.0, fv, fz, cx, topY, halfW, isoSlope);
                    float r = (i % 4 == 0) ? 1.1 : 0.7;
                    if (length(gp - fp) <= r) {
                        color = mix(color, float3(1.0), 0.88 * wIntensity);
                    }
                }
            }

            // Keep cross mullions sharp over sky/weather
            if (abs(vNorm - 0.5) < 0.032 || abs(zNorm - 0.5) < 0.045) {
                color = baseTex.sample(nearestSampler, in.uv).rgb;
            }
        }

        // 3. Floor & Rug Projected 4-Pane Window Light + Night Lamp Pool (mask.g > 0.5)
        if (mask.g > 0.5) {
            float a = (gp.x - cx) / halfW;
            float b = (gp.y - topY) / isoYScale;
            float uu = 0.5 * (a + b);
            float vv = 0.5 * (b - a);

            if (u.floorPatch.w > 0.005 && uu >= 0.02 && uu <= 0.98 && vv >= 0.02 && vv <= 0.98) {
                float v0 = 0.45, v1 = 0.73;
                float z0 = 28.0, z1 = 70.0;
                float tanU = u.rayParams.z / z1;
                float tanV = u.rayParams.w / z1;
                float zHit = uu / max(tanU, 1e-5);
                float vHit = vv - zHit * tanV;
                if (zHit >= z0 && zHit <= z1 && vHit >= v0 && vHit <= v1) {
                    float zn = (zHit - z0) / (z1 - z0);
                    float vn = (vHit - v0) / (v1 - v0);
                    float edgeFade = min(1.0, min(min(zn, 1.0 - zn), min(vn, 1.0 - vn)) / 0.08);
                    float barZ = min(1.0, abs(zn - 0.5) / 0.055);
                    float barV = min(1.0, abs(vn - 0.5) / 0.050);
                    float mullion = 0.22 + 0.78 * min(barZ, barV);
                    float distFade = 1.0 - zn * 0.26;
                    float strength = u.floorPatch.w * edgeFade * mullion * distFade;
                    color = applyWarmLight(color, u.floorPatch.rgb, strength);
                }
            }

            if (u.envFlags.x > 0.01 && uu >= 0.0 && uu <= 1.0 && vv >= 0.0 && vv <= 1.0) {
                float mul = u.envFlags.x;
                float2 poolCenter = isoProject(0.75, 0.36, 0.0, cx, topY, halfW, isoSlope);
                float2 innerCenter = isoProject(0.82, 0.31, 0.0, cx, topY, halfW, isoSlope);
                float2 d1v = (gp - poolCenter) / float2(120.0, 64.0);
                float d1 = dot(d1v, d1v);
                if (d1 < 1.0) {
                    color = applyWarmLight(color, float3(1.0, 0.74, 0.24), pow(1.0 - d1, 1.45) * 0.46 * mul);
                }
                float2 d2v = (gp - innerCenter) / float2(56.0, 30.0);
                float d2 = dot(d2v, d2v);
                if (d2 < 1.0) {
                    color = applyWarmLight(color, float3(1.0, 0.88, 0.42), pow(1.0 - d2, 1.3) * 0.42 * mul);
                }
            }
        }

        // 4. Volumetric Window Shaft + Dust Motes + Lamp Halo
        if (u.shaft.w > 0.005) {
            float v0 = 0.45, v1 = 0.73;
            float z0 = 28.0, z1 = 70.0;
            float tanU = u.rayParams.z / z1;
            float tanV = u.rayParams.w / z1;
            float2 wTR = isoProject(0.0, v0, z1, cx, topY, halfW, isoSlope);
            float2 wBL = isoProject(0.0, v1, z0, cx, topY, halfW, isoSlope);
            float2 fTR = isoProject(z1 * tanU, v0 + z1 * tanV, 0.0, cx, topY, halfW, isoSlope);
            float2 bv = wBL - wTR;
            float2 rv = fTR - wTR;
            float det = bv.x * rv.y - bv.y * rv.x;
            if (abs(det) > 1.0) {
                float2 d = gp - wTR;
                float s = (d.x * rv.y - d.y * rv.x) / det;
                float t = (bv.x * d.y - bv.y * d.x) / det;
                if (s >= 0.0 && s <= 1.0 && t >= 0.02 && t <= 1.0) {
                    float sideFade = sin(s * 3.14159265);
                    float lengthFade = pow(1.0 - t, 0.85) * min(1.0, t / 0.08);
                    float rayStreak = 0.72 + 0.28 * abs(cos((s - 0.5) * 6.2831853));
                    color = applyWarmLight(color, u.shaft.rgb, u.shaft.w * sideFade * lengthFade * rayStreak);
                }
            }
            if (u.envFlags.z > 0.5) {
                const float3 motes[6] = {
                    float3(0.11, 0.56, 40.0), float3(0.18, 0.62, 30.0), float3(0.24, 0.53, 22.0),
                    float3(0.14, 0.67, 36.0), float3(0.30, 0.58, 16.0), float3(0.21, 0.49, 28.0)
                };
                for (int i = 0; i < 6; ++i) {
                    float bob = sin(elapsed * 1.1 + float(i) * 1.7) * 1.2;
                    float2 mp = isoProject(motes[i].x, motes[i].y, motes[i].z + bob, cx, topY, halfW, isoSlope);
                    if (length(gp - mp) < 0.75) {
                        color = float3(1.0, 0.992, 0.957);
                    }
                }
            }
        }

        if (u.envFlags.x > 0.01) {
            float2 shadeCenter = isoProject(0.88, 0.25, 54.0, cx, topY, halfW, isoSlope);
            float2 d = gp - shadeCenter;
            float r2 = dot(d, d) / 340.0;
            if (r2 < 1.0) {
                color = applyWarmLight(color, float3(1.0, 0.85, 0.42), pow(1.0 - r2, 1.8) * 0.28 * u.envFlags.x);
            }
        }

        // 5. Wind Weather (2): swinging casement sash + wind streaks + drifting leaves
        if (int(u.envFlags.w + 0.5) == 2) {
            float wIntensity = u.weatherParams.x;
            float gust = 0.5 + 0.35 * sin(elapsed * 1.35) + 0.15 * sin(elapsed * 3.1);
            float openAmt = (0.14 + 0.52 * gust) * wIntensity;
            float2 hTop = isoProject(0.0, 0.44, 71.0, cx, topY, halfW, isoSlope);
            float2 hBot = isoProject(0.0, 0.44, 27.0, cx, topY, halfW, isoSlope);
            float sashU = 0.17 * openAmt;
            float sashV = 0.44 + 0.15 * (1.0 - openAmt * 0.45);
            float2 eTop = isoProject(sashU, sashV, 71.0, cx, topY, halfW, isoSlope);
            float2 eBot = isoProject(sashU, sashV, 27.0, cx, topY, halfW, isoSlope);
            float frameDist = min(
                min(sdSegment(gp, hTop, eTop), sdSegment(gp, eTop, eBot)),
                min(sdSegment(gp, eBot, hBot), sdSegment(gp, hBot, hTop))
            );
            if (frameDist < 1.2) {
                color = isDark ? float3(0.243, 0.298, 0.431) : float3(0.780, 0.545, 0.306);
            }
            for (int i = 0; i < 2; ++i) {
                float prog = fract(elapsed * (0.48 + float(i) * 0.15) + float(i) * 0.55);
                float fade = sin(prog * 3.14159265) * 0.48 * wIntensity;
                float su = 0.02 + prog * 0.36;
                float bv = 0.50 + float(i) * 0.14 + sin(prog * 6.0) * 0.03;
                float bz = 48.0 - prog * 18.0;
                float2 p0 = isoProject(su, bv, bz, cx, topY, halfW, isoSlope);
                float2 p2 = isoProject(su + 0.12, bv - 0.01, bz - 1.0, cx, topY, halfW, isoSlope);
                if (sdSegment(gp, p0, p2) < 0.7) {
                    color = mix(color, float3(1.0), fade);
                }
            }
            const float3 leafCols[3] = {
                float3(0.420, 0.749, 0.349),
                float3(0.918, 0.702, 0.031),
                float3(0.290, 0.871, 0.502)
            };
            for (int i = 0; i < 3; ++i) {
                float seed = float(i) * 0.37;
                float prog = fract(elapsed * 0.32 + seed);
                float fade = sin(prog * 3.14159265) * wIntensity;
                float lu = 0.02 + prog * 0.42;
                float lv = 0.52 + float(i) * 0.09 + sin(elapsed * 3.0 + seed * 9.0) * 0.04;
                float lz = 54.0 - prog * 44.0;
                float2 lp = isoProject(lu, lv, lz, cx, topY, halfW, isoSlope);
                if (abs(gp.x - lp.x) < 1.3 && abs(gp.y - lp.y) < 0.8) {
                    color = mix(color, leafCols[i], fade);
                }
            }
        }

        // 6. Window Hover Highlight Quad
        if (u.weatherParams.y > 0.5) {
            float2 tl = isoProject(0.0, 0.74, 72.0, cx, topY, halfW, isoSlope);
            float2 tr = isoProject(0.0, 0.44, 72.0, cx, topY, halfW, isoSlope);
            float2 br = isoProject(0.0, 0.44, 26.0, cx, topY, halfW, isoSlope);
            float2 bl = isoProject(0.0, 0.74, 26.0, cx, topY, halfW, isoSlope);
            float edge = min(
                min(sdSegment(gp, tl, tr), sdSegment(gp, tr, br)),
                min(sdSegment(gp, br, bl), sdSegment(gp, bl, tl))
            );
            if (edge < 1.1) {
                float3 hi = isDark ? float3(0.910, 0.659, 0.220) : float3(0.961, 0.651, 0.137);
                color = mix(color, hi, 0.9);
            }
        }

        return float4(color, 1.0);
    }
    """#
}
