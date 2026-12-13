shader_type spatial;
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

// For the fitted "glass" panels only, not "display_glass" or "water".
// Opaque, illustrative glazing: a few folds of fabric and diffuse reflected
// colour. No visibility into rooms, screen reading, or texture dependency.
varying vec3 metres;
varying vec3 outward;
varying float u_metres;
varying vec2 chord;

void vertex() {
    metres = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    outward = normalize(MODEL_NORMAL_MATRIX * NORMAL);
    // The GLB has continuous metre UVs, not window-local texture coordinates.
    // At both vertices of a jamb, U is identical. Interpolation between
    // jambs traces a chord of the unit circle with the same endpoints in
    // both triangles, independent of the importer's vertex/index ordering.
    u_metres = UV.x * 2.4;
    chord = vec2(cos(u_metres), sin(u_metres));
}

void fragment() {
    vec3 base = COLOR.rgb;
    vec3 glow = vec3(0.0);
    float rough = 0.14;
    float metal = 0.32;
    vec2 du = vec2(dFdx(u_metres), dFdy(u_metres));
    vec2 dv = vec2(dFdx(metres.y), dFdy(metres.y));
    vec2 axis = dFdx(chord) * du.x + dFdy(chord) * du.y;
    float footprint = max(length(du), length(dv));

    // Retain the original dark transom above each ground-floor display.
    // Upper glazing spans 6.785–8.475 m in this exterior. Thin painted
    // frames and any actual blind geometry remain in front of the panel.
    if (metres.y > 6.72 && metres.y < 8.54 && abs(outward.y) < 0.1) {
        vec3 n = normalize(outward);
        vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), n));
        vec3 eye = normalize(CAMERA_POSITION_WORLD - metres);
        float frontal = clamp(dot(eye, n), 0.0, 1.0);
        // Recover the chord direction and half span. This maps any fitted
        // window width under pi metres back to [0,1] without new vertex data.
        vec2 along = axis * inversesqrt(max(dot(axis, axis), 1e-16));
        vec2 middle = vec2(along.y, -along.x);
        float cosine = clamp(dot(middle, chord), 0.0, 0.98);
        float x = clamp(dot(along, chord) * inversesqrt(1.0 - cosine*cosine), -1.0, 1.0);
        float half_width = acos(cosine);
        vec2 uv = vec2(0.5 + 0.5*x, (metres.y-6.785) / 1.69);
        vec2 centre = metres.xz - right.xz * (x * half_width);
        float motif = 0.5 + 0.5 * sin(dot(centre, vec2(0.77, 1.35)) + base.r*24.0);
        float cloth = 0.5 + 0.5 * cos(dot(centre, vec2(1.64, -0.99)) + base.b*33.0);
        float visible = 1.0 - smoothstep(0.14, 0.33, footprint);
        float detail = 1.0 - smoothstep(0.039, 0.108, footprint);
        // A shallow offset moves the curtains behind the mullions rather
        // than painting them on the outside. Fade fine folds with distance.
        float slope = dot(eye, right) / max(0.24, frontal);
        float cloth_x = half_width*x - 0.095*slope;
        float left = mix(-0.98, -0.12, motif);
        float edge = 0.018 + footprint * 0.79;
        float opening = 0.15 + 0.135*cloth + 0.07*uv.y + 0.035*sin(3.8*uv.y);
        float curtain = smoothstep(opening-edge, opening+edge,
            abs(cloth_x/half_width - 0.15*(cloth-0.5)) + left*0.62);
        float wave = 31.7*cloth_x + motif*7.1 + 0.57*sin(uv.y*2.1 + cloth*4.4);
        float fold = 1.0 + detail*(0.18*sin(wave) + 0.048*cos(wave*1.79));
        vec3 linen = mix(vec3(0.099,0.118,0.128),vec3(0.161,0.133,0.105),cloth);
        float privacy = curtain*smoothstep(0.10,0.67,motif) * 0.83;
        vec3 inside = mix(base*mix(0.41,0.80,cloth), linen*fold, privacy);
        // Frame contact and very small differences in the individual
        // panes. No added lines; use the existing 4-by-3 muntin rhythm.
        vec2 grid = uv * vec2(4.0,3.0);
        vec2 margin = (0.5-abs(fract(grid)-0.5))*vec2(half_width*0.5,1.69/3.0);
        float inset = smoothstep(0.0,0.079,min(margin.x,margin.y));
        float panel = sin(dot(floor(grid),vec2(1.652,3.74)) + cloth*4.94);
        inside *= 1.0 + detail*(0.074*panel - 0.24*(1.0-inset));
        inside *= 1.0 - 0.32*smoothstep(0.73,1.0,uv.y);

        // Broad, deliberately indistinct cool and leaf-coloured reflections.
        // The renderer still supplies the environment's specular response.
        vec3 bounce = reflect(-eye,n);
        vec2 field = metres.xz*0.65 + bounce.xz*(4.4/max(frontal,0.28));
        field += vec2(0.47, -0.32)*metres.y + detail*panel*0.14;
        float shade = sin(field.x + sin(field.y*1.41)) + 0.63*cos(field.y*1.85-field.x*0.74);
        float leaf = smoothstep(-0.54,0.72,shade) * (1.0-smoothstep(0.17,0.72,bounce.y));
        vec3 reflection = mix(vec3(0.014,0.024,0.035),vec3(0.004,0.010,0.008),leaf);
        float energy = 0.59 + 0.33*uv.y + 0.55*pow(1.0-frontal,2.0);
        energy *= 1.0 - 0.5*privacy + detail*panel*0.07;
        glow = reflection * energy * visible;
        base = mix(base, inside, visible);
        rough += 0.045*visible;
        metal -= 0.045*visible;
    }
    ALBEDO = base;
    EMISSION = glow;
    ROUGHNESS = rough;
    METALLIC = metal;
    SPECULAR = 0.5;
}
