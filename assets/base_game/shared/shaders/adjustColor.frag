#pragma header

uniform float hueCos;
uniform float hueSin;
uniform float saturation;
uniform float brightness;
uniform float contrast;

vec3 applyHue(vec3 aColor)
{
    vec3 k = vec3(0.57735, 0.57735, 0.57735);
    return aColor * hueCos + cross(k, aColor) * hueSin + k * dot(k, aColor) * (1.0 - hueCos);
}

vec3 applyHSBCEffect(vec3 color)
{
    color = clamp(color + ((brightness) / 255.0), 0.0, 1.0);

    color = applyHue(color);

    color = clamp((color - 0.5) * (1.0 + ((contrast) / 255.0)) + 0.5, 0.0, 1.0);

    vec3 intensity = vec3(dot(color, vec3(0.30980392156, 0.60784313725, 0.08235294117)));
    color = clamp(mix(intensity, color, (1.0 + (saturation / 100.0))), 0.0, 1.0);

    return color;
}

void main()
{
	vec4 textureColor = texture2D(bitmap, openfl_TextureCoordv);

	vec3 outColor = applyHSBCEffect(textureColor.rgb);

	gl_FragColor = vec4(outColor * textureColor.a, textureColor.a);
}
