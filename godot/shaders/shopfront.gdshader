shader_type spatial;
render_mode cull_back, depth_draw_opaque, specular_schlick_ggx;

// Bind only to the S2 "display_glass" slot, never upper glass or water.
// A shallow, virtual display case for otherwise opaque shopfronts. Geometry
// still owns the door, the frame, the contact plane and all play collision.
// The display is original set dressing, not a claim about a real business.
uniform float ground_height_m = 0.0;
uniform float display_energy : hint_range(0.0, 2.0) = 0.71;
uniform float reflection_energy : hint_range(0.0, 1.0) = 0.65;
varying vec3 position_m;
varying vec3 outward;

void vertex() {
    position_m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    outward = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float seed2(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float noise2(vec2 p) {
    vec2 cell = floor(p);
    vec2 t = fract(p);
    t = t*t*(3.0-2.0*t);
    return mix(
        mix(seed2(cell), seed2(cell + vec2(1,0)), t.x),
        mix(seed2(cell + vec2(0,1)), seed2(cell + vec2(1,1)), t.x), t.y
    );
}

float band(float x, float a, float b, float blur) {
    return smoothstep(a-blur, a+blur, x) * (1.0-smoothstep(b-blur, b+blur, x));
}

// Richly colored stock reads through the glass as small pools of color.
// Browner fixtures stay in linear space to keep the shaded passages dark.
vec3 stock(float style, float tone) {
    vec3 neutral = mix(vec3(0.042,0.027,0.016),vec3(0.62,0.43,0.28),tone*tone);
    vec3 garment = mix(vec3(0.29,0.032,0.016),vec3(0.020,0.087,0.12),step(0.61,style));
    return mix(neutral,garment,0.92*band(style,0.42,0.88,0.04));
}

// Small volumes on the rear wall. The three families deliberately use
// different silhouettes: spines, glass bottles and folded fabrics.
vec3 shelves(vec2 p, float signature, vec3 lamp) {
    float tier_height = mix(0.36,0.54,signature);
    float tier = floor((p.y-0.24)/tier_height);
    float v = fract((p.y-0.24)/tier_height);
    float fixture = seed2(vec2(tier,signature*113.0));
    bool books = signature < 0.335;
    bool bottles = signature >= 0.335 && signature < 0.55;
    float pitch = books ? 0.061 : (bottles ? 0.111 : 0.335);
    float x = p.x/pitch + tier*6.25;
    float item = floor(x);
    float u = fract(x);
    float key = seed2(vec2(item,tier+signature));
    float tone = seed2(vec2(tier,item+23.0));
    float top = 0.58+0.28*key;
    float mask = band(v,0.095,top,0.012) * band(u,0.04,0.96,0.018);
    vec3 item_color = stock(key,tone);
    if (books) {
        float edge = smoothstep(0.08,0.22,u) * (1.0-smoothstep(0.75,0.94,u));
        float lettering = band(v,top-0.18,top-0.05,0.01)*band(u,0.34,0.66,0.02);
        item_color *= 0.52 + edge*0.5;
        item_color += vec3(0.56,0.37,0.17)*(0.45*lettering+0.62*band(v,0.15,0.17,0.01));
    } else if (bottles) {
        float slender = v/top;
        float radius = 0.32 - 0.21*smoothstep(0.59,0.80,slender);
        mask = band(v,0.1,top,0.012)*(1.0-smoothstep(radius-0.03,radius,abs(u-0.5)));
        item_color = mix(vec3(0.036,0.051,0.017),vec3(0.26,0.079,0.011),key);
        item_color += vec3(0.52,0.32,0.16)*band(slender,0.28,0.57,0.018)*band(u,0.25,0.75,0.02);
        item_color += vec3(0.34)*band(u,0.33,0.374,0.025)+vec3(0.19)*band(slender,0.92,1.0,0.02);
    } else {
        float count = 2.0+floor(tone*4.0);
        float layer = (v-0.095)*7.1;
        float fold = fract(layer);
        float tint = seed2(vec2(floor(layer)+item,tier+item));
        float rim = length(vec2((max(0.0,abs(u-0.5)-0.32))*5.3,fold-0.5));
        mask = band(layer,0.0,count,0.04)*(1.0-smoothstep(0.42,0.48,rim));
        item_color = stock(tint,tone)*(0.45+0.66*fold);
    }
    vec3 color = mix(vec3(0.053,0.029,0.016)*(0.67+1.90*v*v),item_color*(0.57+v*0.91),mask);
    color = mix(color, vec3(0.031,0.017,0.009),band(v,0.0,0.094,0.009));
    color += lamp*(0.55*band(v,0.907,0.946,0.015)+0.120*pow(v,7.0));
    float upright = band(fract(p.x/1.20),0.004,0.042,0.005);
    color = mix(color,vec3(0.025,0.018,0.012),upright);
    float bay = fract(p.x/1.20)-0.5;
    float pool = exp(-6.0*bay*bay) * (1.0-0.18*abs(p.y-1.6));
    return color * (0.48 + 0.72*pool + 0.26*fixture);
}

// Five original block-print compositions for the existing framed displays.
// They are glass dressing, not branding, photographed art, or visible rooms.
float ink(float d, float soft) {
    return 1.0-smoothstep(-soft,soft,d);
}

float rectangle(vec2 q, vec2 radius) {
    vec2 edge = abs(q)-radius;
    return max(edge.x,edge.y);
}

vec3 block_print(vec2 q, float plate, float variation, float aa) {
    vec3 paper = vec3(0.72,0.578,0.374);
    vec3 gold = vec3(0.64,0.278,0.058);
    vec3 rust = vec3(0.348,0.055,0.022);
    vec3 indigo = vec3(0.009,0.033,0.055);
    vec3 teal = vec3(0.016,0.141,0.133);
    vec3 ink_blue = mix(indigo,teal,variation);
    if (plate<0.5) {
        // Three bays of a shaded arcade, against a warm evening sky.
        vec3 col = mix(gold,paper,smoothstep(0.21,1.0,q.y));
        float x = mod(q.x+0.33333,0.66667)-0.33333;
        float arch = length(vec2(x, max(0.0,q.y-0.03)*0.66));
        col = mix(col,ink_blue,ink(q.y+0.19+0.12*sin(q.x*4.1),aa));
        col = mix(col,rust,ink(q.y-0.61,aa)*ink(0.236-arch,aa));
        col = mix(col,indigo,ink(q.y-0.65,aa)*ink(0.246-arch,aa)*ink(arch-0.279,aa));
        col = mix(col,paper,band(q.y,0.53,0.56,aa));
        return mix(col,indigo,ink(q.y+0.65-0.23*q.x,aa));
    }
    if (plate<1.5) {
        // A branching stem, printed as alternating tapered leaves.
        float row = clamp(floor((q.y+0.87)*3.15),0.0,4.0);
        float stem = 0.11*sin(3.1*q.y+variation);
        float u = (q.x-stem)*mix(-1.0,1.0,mod(row,2.0));
        float t = u/(0.69-0.044*row);
        float v = q.y+0.793-row/3.15-0.164*t;
        float leaf = abs(v)-0.375*t*(1.0-t);
        float trunk = max(abs(q.x-stem)-0.018,q.y-0.78);
        vec3 col = mix(ink_blue,paper,ink(min(trunk,leaf),aa));
        float bud = length(vec2(q.x-stem,(q.y-0.78)*1.65));
        return mix(col,gold,ink(bud-0.118,aa));
    }
    if (plate<2.5) {
        // Eight-point cut-paper medallion with a brass-coloured keyline.
        vec2 d = vec2(q.x+q.y,q.x-q.y)*0.707107;
        float oct = min(max(abs(q.x),abs(q.y)),max(abs(d.x),abs(d.y)));
        vec3 col = mix(teal,paper,ink(oct-0.667,aa));
        col = mix(col,rust,ink(oct-0.572,aa));
        col = mix(col,gold,ink(oct-0.463,aa));
        col = mix(col,indigo,ink(oct-0.355,aa));
        return mix(col,paper,ink(length(q)-0.123,aa));
    }
    if (plate<3.5) {
        // Retain one landscape in the set. Contours differ by display.
        vec3 col = mix(paper,vec3(0.35,0.46,0.47),smoothstep(-0.1,1.0,q.y));
        float disc = length(vec2((q.x-0.73*variation+0.41)*1.6,q.y-0.41));
        col = mix(col,rust,ink(disc-0.227,aa));
        float ridge = q.y+0.03+0.21*sin(2.9*q.x+variation)+0.09*sin(6.5*q.x);
        col = mix(col,teal,ink(ridge,aa));
        col = mix(col,indigo,ink(q.y+0.48-0.22*q.x+0.12*cos(3.2*q.x),aa));
        return mix(col,gold,ink(abs(q.y+0.62+0.14*sin(3.4*q.x))-0.038,aa));
    }
    // Paired arch studies, warm and cool, with long, offset shadows.
    vec3 col = mix(paper,gold,ink(q.y-0.16,aa));
    float arch = length(vec2(q.x,max(0.0,q.y-0.34)*2.6));
    col = mix(col,mix(rust,teal,step(0.5,variation)),ink(arch-0.79,aa));
    col = mix(col,indigo,ink(length(vec2(q.x-0.10,max(0.0,q.y-0.18)*2.6))-0.46,aa));
    return mix(col,ink_blue,ink(q.y+0.68+0.34*q.x,aa));
}

vec3 framed_print(vec2 local, float bay, float key, float style, vec3 wall, float spot, float px, vec3 lamp) {
    // Keep a distinct composition in each neighbouring bay. Positions are
    // metres on the existing virtual back plane and never depend on time.
    float plate = mod(bay+floor(key*37.0),5.0);
    vec2 q = local*vec2(1.65,1.0)-vec2(0.075*(style-0.5),0.04+0.09*style);
    vec2 size = vec2(0.624,0.416);
    if (plate==1.0) { size=vec2(0.372,0.605); }
    if (plate==2.0) { size=vec2(0.484); }
    float variation = style;
    if (plate==4.0) {
        variation = step(0.0,q.x);
        q.x -= mix(-0.281,0.281,variation);
        size=vec2(0.23,0.505);
    }
    float edge = rectangle(q,size);
    float shade = rectangle(q-vec2(0.016,-0.036),size);
    vec3 col = wall*(0.73+0.21*style)*(1.0-0.55*ink(shade,0.047));
    if (edge<px) {
        vec3 rim = mix(vec3(0.025,0.014,0.009),vec3(0.156,0.072,0.018),style);
        rim *= 0.62 + 0.41*smoothstep(-0.022,-0.009,edge);
        vec2 opening = size-vec2(0.068+0.026*style);
        vec3 front = vec3(0.66,0.554,0.394);
        vec3 art = block_print(q/opening,plate,variation,px/min(opening.x,opening.y));
        front = mix(front,art,ink(rectangle(q,opening),px));
        front = mix(rim,front,ink(edge+0.027,px));
        col = mix(col,front*(0.38+spot*0.66),ink(edge,px));
    }
    // A picture light sized to the frame, with a small brass support.
    vec2 light = local*vec2(1.65,1.0)-vec2(0.075*(style-0.5),0.91);
    float span = plate==4.0 ? 0.34 : 0.076+0.48*size.x;
    float mount = rectangle(light-vec2(0.0,0.055),vec2(0.021,0.059));
    float shell = rectangle(light,vec2(span,0.028));
    float diffuser = rectangle(light+vec2(0.0,0.017),vec2(span-0.021,0.008));
    col = mix(col,vec3(0.195,0.086,0.022),ink(min(mount,shell),px));
    col += 1.68*lamp*ink(diffuser,px);
    return col;
}

// An inset fitting with a lit wall. Alternate framed art and hanging
// textiles rather than repeating a single bright rack along the whole arc.
vec3 fitting(vec2 p, float key, vec3 lamp, bool textile, float px) {
    float width = textile ? 0.775 : 1.65;
    float bay = floor(p.x/width);
    vec2 q = vec2(fract(p.x/width)-0.5,p.y-1.61);
    float style = seed2(vec2(bay, key));
    float edge = smoothstep(0.36,0.48,abs(q.x));
    float spot = exp(-5.4*q.x*q.x - 0.95*(q.y-0.57)*(q.y-0.57));
    float vein = noise2(p*vec2(72.0,3.0)) - 0.5;
    vec3 wall = mix(vec3(0.093,0.046,0.021),vec3(0.48,0.36,0.24),step(0.71,key));
    vec3 col = wall * (0.45+0.17*vein+spot*1.45-0.15*edge);
    if (!textile) {
        col = framed_print(q,bay,key,style,col,spot,px,lamp);
    } else {
        // Rail, hangers and drape. Creases vary smoothly down each length.
        col += vec3(0.25,0.19,0.10)*band(q.y,0.716,0.738,0.003);
        float hanger = abs(q.x)*0.55 + q.y;
        col = mix(col,vec3(0.55,0.35,0.12),band(hanger,0.60,0.618,0.004)*band(q.x,-0.32,0.32,0.008));
        col += vec3(0.34,0.22,0.13)*band(q.x,-0.01,0.01,0.003)*band(q.y,0.60,0.73,0.004);
        float hem = -0.42-0.29*style;
        float fall = clamp((0.59-q.y)/(0.60-hem),0.0,1.0);
        float x = q.x+0.011*sin(11.0*q.y+style*37.0);
        float across = abs(x);
        float cut = 0.27+0.062*fall+0.080*band(fall,0.13,0.44,0.085);
        float neckline = 0.594-0.46*across-0.14*(1.0-smoothstep(0.0,0.123,across));
        float fold = 0.71+0.16*cos(43.0*x+3.0*fall)+0.09*cos(x*91.0+fall);
        float lower = hem+0.018*cos(x*51.0+style);
        float cloth = band(q.y,lower,neckline,0.007)*(1.0-smoothstep(cut-0.01,cut,across));
        vec3 dye = stock(style,0.55+style*0.34)*fold*(1.38-0.68*fall);
        dye += vec3(0.39,0.21,0.089)*(band(q.y,lower+0.06,lower+0.08,0.003)+band(across,0.009,0.016,0.004)*band(q.y,0.16,0.47,0.01));
        col = mix(col,dye,cloth);
    }
    col = mix(col,vec3(0.036,0.022,0.012),smoothstep(0.474,0.485,abs(q.x)));
    if (textile) {
        col += lamp*band(q.y,0.91,0.95,0.008)*band(q.x,-0.36,0.36,0.012);
    }
    return col;
}

// Solid counter with a raised trim and bevel. Its top and sides reveal the
// viewing angle; a flat sticker on the glass would not move against the wall.
vec3 counter(vec3 interior, vec2 p, vec2 slope, float key, vec3 lamp) {
    float cell = floor((p.x+0.53*slope.x)/1.78);
    float mid = (cell+0.5)*1.78;
    float style = seed2(vec2(cell,key+17.0));
    if (style < 0.35 || key > 0.735) { return interior; }
    float top = 0.59+0.24*style;
    vec3 eye = vec3(p.x-mid,p.y-(top+0.21)*0.5,-0.80);
    vec3 dir = vec3(slope,1.0);
    vec3 halfsize = vec3(0.60,(top-0.21)*0.5,0.275);
    vec3 inv = 1.0 / (dir+vec3(0.00001));
    vec3 corner_a = (-halfsize-eye)*inv;
    vec3 corner_b = (halfsize-eye)*inv;
    vec3 t0 = min(corner_a,corner_b);
    vec3 t1 = max(corner_a,corner_b);
    float t = max(t0.x,max(t0.y,t0.z));
    float exit_depth = min(t1.x,min(t1.y,t1.z));
    if (t < exit_depth) {
        vec3 point = eye+t*dir;
        float lower = point.y+halfsize.y;
        float edge = halfsize.y-point.y;
        float flutes = 0.15*band(fract(point.x*23.0),0.15,0.28,0.03);
        float veneer = 0.62+0.42*lower+0.15*noise2(point.xy*vec2(92.0,3.1))-flutes;
        interior = vec3(0.128,0.057,0.028)*veneer*(t == t0.x ? 0.46 : 1.0);
        interior += lamp*band(edge,0.058,0.074,0.003)*0.79;
        interior = mix(interior,vec3(0.31,0.235,0.163),1.0-smoothstep(0.03,0.035,edge));
        if (t == t0.y) {
            interior += vec3(0.10,0.065,0.036)*noise2(point.xz*9.0);
        }
    }
    vec2 item = p+0.74*slope-vec2(mid,top);
    if (key < 0.335) {
        // Stacks of books on the front counter.
        float stack = floor((item.x+0.47)/0.315);
        float index = floor(item.y/0.043);
        float amount = 1.0+floor(5.0*seed2(vec2(stack,cell)));
        float tone = seed2(vec2(stack+index,cell));
        float u = fract((item.x+0.47)/0.315)-0.5;
        float box = band(item.x,-0.47,0.47,0.003)*band(item.y,0.0,amount*0.043,0.002)*band(u,-0.39+tone*0.09,0.38+tone*0.04,0.01);
        vec3 cover = mix(stock(tone,style),vec3(0.53,0.40,0.27),0.67*band(fract(item.y/0.043),0.13,0.85,0.04));
        return mix(interior,cover,box);
    }
    // Paper carry-bags with two thin handles, different sizes per display.
    float slot = floor((item.x+0.48)/0.32);
    if (abs(item.x)<0.48 && item.y>=0.0) {
        float id = seed2(vec2(slot+key,cell));
        float width = 0.082+id*0.052;
        float h = 0.16+id*0.22;
        float u = fract((item.x+0.48)/0.32)-0.5;
        float offset = u*0.32;
        float handle = length(vec2(offset*1.44,item.y-h));
        float cord = band(handle,0.06,0.068,0.002)*smoothstep(h,h+0.009,item.y);
        interior = mix(interior,vec3(0.04,0.02,0.014),cord);
        float front = band(offset,-width,width,0.002)*band(item.y,0.0,h,0.003);
        vec3 paper = stock(id,style)*(0.79+0.33*item.y/h);
        paper *= 1.0 - 0.23*band(abs(offset),width-0.023,width-0.01,0.005);
        paper += vec3(0.21,0.13,0.052)*band(item.y,h*0.48,h*0.54,0.002)*band(abs(offset),0.0,width*0.57,0.01);
        interior = mix(interior,paper,front);
    }
    return interior;
}

vec3 showcase(vec2 pos, vec2 slope, float key, float px) {
    const float ceiling = 2.90;
    const float floor_y = 0.22;
    float depth = 1.72+1.85*key;
    vec3 lamp = mix(vec3(1.00,0.62,0.31), vec3(1.0,0.82,0.56), key);
    // Intersect the view ray with the back wall, ceiling and shop floor.
    float floor_t = (pos.y - floor_y) / max(0.001, -slope.y);
    float ceil_t = (ceiling - pos.y) / max(0.001, slope.y);
    // Mid-depth partitions close off long grazing views into adjoining
    // shops. They are internal fittings, not an invented walkable room.
    float partition = (0.5-fract((pos.x+0.94*slope.x)/4.8))*4.8;
    float side_t = 0.94 + (2.4+sign(slope.x)*partition)/max(0.001,abs(slope.x));
    float z = min(min(depth,side_t),min(floor_t,ceil_t));
    vec2 hit = pos + z*slope;
    vec3 color;
    if (z == floor_t) {
        vec2 tile = fract(vec2(hit.x,z)*1.7);
        float grout = 1.0-smoothstep(0.0,0.025,min(tile.x,tile.y));
        color = vec3(0.20,0.13,0.085) * (0.80+0.18*noise2(hit*5.0)-grout*0.22);
        color += lamp * 0.11 * pow(max(0.0, 1.0 - abs(fract(hit.x*0.65)-0.5)*2.0),4.0);
    } else if (z == ceil_t) {
        vec2 lamps = (fract(vec2(hit.x/1.08, z*0.81))-0.5)*vec2(1.08,1.235);
        float radius = length(lamps);
        color = vec3(0.11,0.086,0.061) + lamp * (0.39*exp(-12.0*radius) + 2.25*(1.0-smoothstep(0.053,0.078,radius)));
    } else if (z == side_t) {
        float u = z-0.94;
        float flute = band(fract(u*14.0),0.1,0.21,0.02);
        color = vec3(0.096,0.048,0.029)*(0.71+0.27*noise2(vec2(u*51.0,hit.y*2.3))-0.21*flute);
        color += lamp*(0.25*exp(-5.0*u)+0.78*band(u,0.042,0.057,0.004));
    } else if (key>0.735) {
        color = fitting(hit,key,lamp,false,px);
    } else if (key>0.55 && hit.y>0.75 && hit.y<2.65) {
        color = fitting(hit,key,lamp,true,px);
    } else {
        color = shelves(hit,key,lamp);
    }
    return counter(color,pos,slope,key,lamp);
}

void fragment() {
    vec3 n = normalize(outward);
    vec3 ray = normalize(position_m-CAMERA_POSITION_WORLD);
    float front = clamp(-dot(ray,n),0.0,1.0);
    float h = position_m.y - ground_height_m;
    vec3 pane = min(COLOR.rgb, vec3(0.029,0.049,0.053));
    vec3 glow = vec3(0.);
    if (abs(n.y) < 0.5 && h > 0.16 && h < 2.95) {
        vec3 right = normalize(cross(vec3(0.0,1.0,0.0),n));
        vec2 p = vec2(dot(position_m,right),h);
        vec2 slope = vec2(dot(ray,right),ray.y) / max(front,0.11);
        float key = seed2(floor(n.xz*156.0 + vec2(43.5,22.5)));
        float eye_distance = distance(position_m,CAMERA_POSITION_WORLD);
        float far_fade = 1.0 - smoothstep(18.0,38.0,eye_distance);
        float transmission = smoothstep(0.04,0.62,front);
        vec3 display = vec3(0.101,0.074,0.045);
        if (far_fade > 0.0 && front > 0.10) {
            // Approximate half a pixel on the back plane, including grazing angles.
            float px = (eye_distance + (1.72+1.85*key)/front) /
                (max(front,0.30) * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
            display = mix(display,showcase(p,slope,key,clamp(px,0.003,0.042)),far_fade);
        }
        float lights = mix(0.095,1.17,smoothstep(0.16,0.31,key));
        glow = display * display_energy * lights * (0.08+0.92*transmission);
        // A soft, view-dependent tint suggests foliage in polished glass;
        // the renderer still supplies actual specular lighting/reflections.
        vec3 bounce = reflect(ray,n);
        vec2 mirror = p + vec2(dot(bounce,right),bounce.y) * (8.1 / max(front,0.16));
        float canopy = noise2(mirror*0.36) + 0.33*noise2(mirror*1.9);
        float leaf = smoothstep(0.47,0.95,canopy) * smoothstep(-2.0,1.0,mirror.y) * (1.0-smoothstep(6.,12.,mirror.y));
        vec3 reflection = mix(vec3(0.075,0.094,0.113),vec3(0.026,0.048,0.025),leaf);
        // Wide, defocused traces of the posts opposite the window. The
        // offset changes with view rather than being painted onto the glass.
        float strip = abs(fract((p.x+3.15*slope.x)/2.9)-0.50);
        float post = (1.0-smoothstep(0.069,0.153,strip))*band(h+3.15*slope.y,0.0,4.35,0.08);
        reflection = mix(reflection,vec3(0.26,0.248,0.23),post*0.63);
        glow += reflection * (0.13+pow(1.0-front,2.0))*reflection_energy;
        pane *= 0.58;
    }
    ALBEDO = pane;
    SPECULAR = 0.78;
    ROUGHNESS = 0.164;
    METALLIC = 0.34;
    EMISSION = glow;
}
